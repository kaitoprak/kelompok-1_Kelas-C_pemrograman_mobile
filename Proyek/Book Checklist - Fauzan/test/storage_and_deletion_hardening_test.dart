import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/account_deletion_service.dart';
import 'package:my_shelf/data/cover_storage.dart';
import 'package:my_shelf/features/edit_entry/cover_handling.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

String _url(String path) =>
    'https://firebasestorage.googleapis.com/v0/b/bucket/o/'
    '${Uri.encodeComponent(path)}?alt=media&token=t';

class _Store implements CoverStore {
  final Map<String, String> objects = {};
  final List<String> deleted = [];
  Object? uploadError;
  Object? deleteError;

  @override
  Future<String> upload(String path, Uint8List bytes, String type) async {
    final error = uploadError;
    if (error != null) throw error;
    objects[path] = type;
    return _url(path);
  }

  @override
  Future<void> delete(String path) async {
    final error = deleteError;
    if (error != null) throw error;
    deleted.add(path);
    objects.remove(path);
  }

  @override
  Future<List<String>> list(String folder) async => [
    for (final path in objects.keys)
      if (path.startsWith('$folder/')) path,
  ];

  @override
  String? pathFromUrl(String url) =>
      storagePathFromDownloadUrl(url, bucket: 'bucket');
}

/// Firebase Storage whose folder listing fails with [code].
class _FailingStorage implements FirebaseStorage {
  _FailingStorage(this.code);

  final String code;

  @override
  String get bucket => 'bucket';

  @override
  Reference ref([String? path]) => _FailingReference(code);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingReference implements Reference {
  _FailingReference(this.code);

  final String code;

  @override
  Future<ListResult> listAll() async =>
      throw FirebaseException(plugin: 'firebase_storage', code: code);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Cleaner implements AccountDataCleaner {
  final List<String> steps = [];

  @override
  Future<void> deleteProfileAndUsername(String uid) async =>
      steps.add('profile');
  @override
  Future<void> deleteFollows(String uid) async => steps.add('follows');
  @override
  Future<void> deletePublicMedia(String uid) async => steps.add('public');
  @override
  Future<void> deletePrivateMedia(String uid) async => steps.add('media');
  @override
  Future<void> deleteDevices(String uid) async => steps.add('devices');
  @override
  Future<void> deleteUserDocument(String uid) async => steps.add('userDoc');
}

// MockUser (firebase_auth_mocks) itself has mutable fields; this subclass
// adds none.
// ignore: must_be_immutable
class _User extends MockUser {
  _User(this.deleted, {this.reauthError})
    : super(uid: 'alice', email: 'alice@example.test');

  final List<bool> deleted;
  final FirebaseAuthException? reauthError;

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential? credential,
  ) async {
    final error = reauthError;
    if (error != null) throw error;
    return super.reauthenticateWithCredential(credential);
  }

  @override
  Future<void> delete() async => deleted.add(true);
}

void main() {
  group('checkPickedCover', () {
    test('accepts a supported image and makes a preview', () {
      final picked = checkPickedCover(_jpeg);
      expect(picked.mimeType, 'image/jpeg');
      expect(picked.previewUri, startsWith('data:image/jpeg;base64,'));
    });

    test('rejects invalid files and files over 2 MB', () {
      expect(
        () => checkPickedCover(Uint8List.fromList('GIF89a'.codeUnits)),
        throwsA(isA<CoverValidationException>()),
      );
      expect(
        () => checkPickedCover(
          Uint8List(CoverRules.maxBytes + 1)..setAll(0, _jpeg),
        ),
        throwsA(isA<CoverValidationException>()),
      );
    });
  });

  group('prepareCoverForSave', () {
    late _Store store;
    late CoverStorage covers;

    setUp(() {
      store = _Store();
      covers = CoverStorage(store, currentUid: () => 'alice');
    });

    test(
      'Storage disabled: keeps the current value, uploads nothing',
      () async {
        final result = await prepareCoverForSave(
          null,
          pending: _jpeg,
          currentPath: '/local/cover.jpg',
        );
        expect(result.imagePath, isNull);
        expect(result.error, isNull);
      },
    );

    test('a new cover is uploaded and replaces the value', () async {
      final result = await prepareCoverForSave(covers, pending: _jpeg);
      expect(result.error, isNull);
      expect(covers.isOwnCover(result.imagePath), isTrue);
    });

    test('a failed upload cancels the save with a clear message', () async {
      store.uploadError = FirebaseException(
        plugin: 'firebase_storage',
        code: 'unavailable',
      );
      final result = await prepareCoverForSave(covers, pending: _jpeg);
      expect(result.imagePath, isNull);
      expect(result.error, contains('could not be uploaded'));
      expect(store.objects, isEmpty);
    });

    test(
      'an invalid file cancels the save with the validation message',
      () async {
        final result = await prepareCoverForSave(
          covers,
          pending: Uint8List.fromList('not an image'.codeUnits),
        );
        expect(result.error, 'Only JPEG, PNG and WebP images are supported.');
      },
    );

    test('a failed legacy migration keeps the old cover and saves', () async {
      store.uploadError = StateError('offline');
      final result = await prepareCoverForSave(
        covers,
        currentPath: 'data:image/jpeg;base64,/9j/4AAQ',
      );
      expect(result.error, isNull);
      expect(result.imagePath, isNull);
    });
  });

  group('cover deletion safety', () {
    test('another user file is never deleted', () async {
      final store = _Store()..objects['users/bob/covers/x.jpg'] = 'image/jpeg';
      final covers = CoverStorage(store, currentUid: () => 'alice');
      await covers.deleteIfOwned(
        _url('users/bob/covers/AAAAAAAAAAAAAAAAAAAA.jpg'),
      );
      await covers.deleteAllCovers('alice');
      expect(store.deleted, isEmpty);
      expect(store.objects, contains('users/bob/covers/x.jpg'));
    });

    test(
      'a failing delete surfaces to the caller (which ignores it)',
      () async {
        final store = _Store()..deleteError = StateError('offline');
        final covers = CoverStorage(store, currentUid: () => 'alice');
        await expectLater(
          covers.deleteIfOwned(
            _url('users/alice/covers/AAAAAAAAAAAAAAAAAAAA.jpg'),
          ),
          throwsStateError,
        );
      },
    );
  });

  group('FirebaseCoverStore.list', () {
    for (final code in [
      'object-not-found',
      'bucket-not-found',
      'project-not-found',
    ]) {
      test('treats $code as an empty folder', () async {
        final store = FirebaseCoverStore(_FailingStorage(code));
        expect(await store.list('users/alice/covers'), isEmpty);
      });
    }

    test('network and permission errors still fail', () async {
      for (final code in [
        'unavailable',
        'unauthorized',
        'retry-limit-exceeded',
      ]) {
        final store = FirebaseCoverStore(_FailingStorage(code));
        await expectLater(
          store.list('users/alice/covers'),
          throwsA(isA<FirebaseException>()),
          reason: code,
        );
      }
    });
  });

  group('AccountDeletionService hardening', () {
    late List<bool> deleted;
    late _Cleaner cleaner;

    setUp(() {
      deleted = [];
      cleaner = _Cleaner();
    });

    AccountDeletionService service(
      _User user, {
      Future<void> Function(String uid)? deleteCovers,
    }) => AccountDeletionService(
      auth: MockFirebaseAuth(signedIn: true, mockUser: user),
      cleaner: cleaner,
      deleteCovers: deleteCovers,
    );

    Future<AccountDeletionException> failure(Future<void> run) async {
      try {
        await run;
      } on AccountDeletionException catch (error) {
        return error;
      }
      fail('Expected AccountDeletionException');
    }

    test('Storage disabled: the covers step is skipped', () async {
      await service(_User(deleted)).deleteAccount(password: 'secret-1');
      expect(cleaner.steps, [
        'profile',
        'follows',
        'public',
        'media',
        'devices',
        'userDoc',
      ]);
      expect(deleted, [true]);
    });

    test(
      'Storage unavailable: stops before the Auth account, retry works',
      () async {
        var storageDown = true;
        Future<void> covers(String uid) async {
          if (storageDown) {
            throw FirebaseException(
              plugin: 'firebase_storage',
              code: 'unavailable',
            );
          }
        }

        final user = _User(deleted);
        final error = await failure(
          service(user, deleteCovers: covers).deleteAccount(password: 'p'),
        );
        expect(error.step, AccountDeletionStep.covers);
        expect(deleted, isEmpty, reason: 'the Auth account must still exist');

        storageDown = false;
        cleaner.steps.clear();
        await service(user, deleteCovers: covers).deleteAccount(password: 'p');
        expect(cleaner.steps, contains('profile'));
        expect(deleted, [true]);
      },
    );

    test('a network failure at re-authentication deletes nothing', () async {
      final user = _User(
        deleted,
        reauthError: FirebaseAuthException(code: 'network-request-failed'),
      );
      final error = await failure(
        service(user).deleteAccount(password: 'secret-1'),
      );
      expect(error.step, AccountDeletionStep.reauthenticate);
      expect(error.code, 'network-request-failed');
      expect(cleaner.steps, isEmpty);
      expect(deleted, isEmpty);
    });
  });
}
