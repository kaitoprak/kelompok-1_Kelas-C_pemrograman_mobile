import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/account_deletion_service.dart';

void main() {
  group('FirestoreAccountDataCleaner', () {
    late FakeFirebaseFirestore firestore;
    late FirestoreAccountDataCleaner cleaner;

    Future<void> put(String path, Map<String, Object?> data) =>
        firestore.doc(path).set(data);

    Future<bool> exists(String path) async =>
        (await firestore.doc(path).get()).exists;

    Future<void> runAll(String uid) async {
      await cleaner.deleteProfileAndUsername(uid);
      await cleaner.deleteFollows(uid);
      await cleaner.deletePublicMedia(uid);
      await cleaner.deletePrivateMedia(uid);
      await cleaner.deleteDevices(uid);
      await cleaner.deleteUserDocument(uid);
    }

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      cleaner = FirestoreAccountDataCleaner(firestore);
      await put('profiles/alice', {'uid': 'alice', 'username': 'alice_reads'});
      await put('usernames/alice_reads', {'uid': 'alice'});
      await put('usernames/alice_old', {'uid': 'alice'}); // left-over claim
      await put('profiles/bob', {'uid': 'bob', 'username': 'bob_reads'});
      await put('usernames/bob_reads', {'uid': 'bob'});
      await put('follows/alice_bob', {
        'followerId': 'alice',
        'followeeId': 'bob',
      });
      await put('follows/bob_alice', {
        'followerId': 'bob',
        'followeeId': 'alice',
      });
      await put('follows/carol_bob', {
        'followerId': 'carol',
        'followeeId': 'bob',
      });
      await put('public_media/alice_m1', {'owner_id': 'alice'});
      await put('public_media/bob_m1', {'owner_id': 'bob'});
      await put('users/alice', {'legacy': true});
      await put('users/alice/media/m1', {'title': 'Dune'});
      await put('users/alice/media/m2', {'title': 'Emma'});
      await put('users/alice/devices/tok1', {'token': 'tok1'});
      await put('users/bob/media/m1', {'title': 'Mine'});
      await put('users/bob/devices/tok2', {'token': 'tok2'});
    });

    test('removes everything the user owns', () async {
      await runAll('alice');
      for (final path in [
        'profiles/alice',
        'usernames/alice_reads',
        'usernames/alice_old',
        'follows/alice_bob',
        'follows/bob_alice',
        'public_media/alice_m1',
        'users/alice',
        'users/alice/media/m1',
        'users/alice/media/m2',
        'users/alice/devices/tok1',
      ]) {
        expect(await exists(path), isFalse, reason: '$path should be gone');
      }
    });

    test('keeps every document of other users', () async {
      await runAll('alice');
      for (final path in [
        'profiles/bob',
        'usernames/bob_reads',
        'follows/carol_bob',
        'public_media/bob_m1',
        'users/bob/media/m1',
        'users/bob/devices/tok2',
      ]) {
        expect(await exists(path), isTrue, reason: '$path should be kept');
      }
    });

    test('never releases a username claimed by someone else', () async {
      // A corrupted profile pointing at bob's name.
      await put('profiles/alice', {'uid': 'alice', 'username': 'bob_reads'});
      await cleaner.deleteProfileAndUsername('alice');
      expect(await exists('profiles/alice'), isFalse);
      expect(await exists('usernames/bob_reads'), isTrue);
    });

    test('handles a user without profile or username', () async {
      await expectLater(cleaner.deleteProfileAndUsername('carol'), completes);
      expect(await exists('profiles/bob'), isTrue);
    });

    test('is idempotent: running it again after success is harmless', () async {
      await runAll('alice');
      await expectLater(runAll('alice'), completes);
      expect(await exists('profiles/bob'), isTrue);
    });

    test('deletes collections larger than one batch', () async {
      for (var i = 0; i < FirestoreAccountDataCleaner.batchSize + 25; i++) {
        await put('users/alice/media/bulk$i', {'title': '$i'});
      }
      await cleaner.deletePrivateMedia('alice');
      final left = await firestore.collection('users/alice/media').get();
      expect(left.docs, isEmpty);
    });
  });

  group('AccountDeletionService', () {
    late List<String> log;
    late _RecordingUser user;
    late _FakeCleaner cleaner;

    AccountDeletionService service({
      Future<void> Function(String uid)? deleteCovers,
    }) => AccountDeletionService(
      auth: MockFirebaseAuth(signedIn: true, mockUser: user),
      cleaner: cleaner,
      deleteCovers: deleteCovers,
    );

    setUp(() {
      log = [];
      user = _RecordingUser(_UserScript(log));
      cleaner = _FakeCleaner(log);
    });

    test('re-authenticates, cleans up in order, deletes Auth last', () async {
      await service(deleteCovers: (uid) async => log.add('covers:$uid'))
          .deleteAccount(
            password: 'secret-1',
            beforeCleanup: (uid) async => log.add('beforeCleanup:$uid'),
          );
      expect(log, [
        'reauthenticate',
        'beforeCleanup:alice',
        'profile:alice',
        'follows:alice',
        'publicMedia:alice',
        'privateMedia:alice',
        'devices:alice',
        'covers:alice',
        'userDocument:alice',
        'authDelete',
      ]);
      expect(user.script.reauthCredential?.providerId, 'password');
    });

    test('a wrong password deletes nothing', () async {
      user.script.reauthError = FirebaseAuthException(code: 'wrong-password');
      final error = await _deletionError(service(), password: 'nope');
      expect(error.step, AccountDeletionStep.reauthenticate);
      expect(error.code, 'wrong-password');
      expect(error.needsPassword, isTrue);
      expect(log, ['reauthenticate']);
    });

    test('a partial failure stops before the Auth account and is '
        'retryable', () async {
      cleaner.failOnceAt = 'publicMedia';
      final error = await _deletionError(service(), password: 'secret-1');
      expect(error.step, AccountDeletionStep.publicMedia);
      expect(error.code, 'unavailable');
      expect(log, isNot(contains('authDelete')));

      log.clear();
      await service().deleteAccount(password: 'secret-1');
      expect(log.first, 'reauthenticate');
      expect(log, contains('publicMedia:alice'));
      expect(log.last, 'authDelete');
    });

    test('requires-recent-login on the Auth delete asks for the password '
        'again', () async {
      user.script.deleteError = FirebaseAuthException(
        code: 'requires-recent-login',
      );
      final error = await _deletionError(service(), password: 'secret-1');
      expect(error.step, AccountDeletionStep.authAccount);
      expect(error.needsPassword, isTrue);
      // All data steps ran; a retry only has to delete the account.
      expect(log, contains('userDocument:alice'));
    });

    test('a failing beforeCleanup hook does not block the deletion', () async {
      await service().deleteAccount(
        password: 'secret-1',
        beforeCleanup: (_) async => throw StateError('push offline'),
      );
      expect(log.last, 'authDelete');
    });

    test('non-Firebase errors are reported without their details', () async {
      cleaner.unexpectedErrorAt = 'follows';
      final error = await _deletionError(service(), password: 'secret-1');
      expect(error.step, AccountDeletionStep.follows);
      expect(error.code, 'unknown');
      expect(error.toString(), isNot(contains('secret')));
    });

    test('nobody signed in', () async {
      final signedOut = AccountDeletionService(
        auth: MockFirebaseAuth(),
        cleaner: cleaner,
      );
      final error = await _deletionError(signedOut, password: 'x');
      expect(error.code, 'no-current-user');
      expect(log, isEmpty);
    });
  });
}

Future<AccountDeletionException> _deletionError(
  AccountDeletionService service, {
  required String password,
}) async {
  try {
    await service.deleteAccount(password: password);
  } on AccountDeletionException catch (error) {
    return error;
  }
  fail('Expected an AccountDeletionException');
}

/// What [_RecordingUser] records and how it should fail.
class _UserScript {
  _UserScript(this.log);

  final List<String> log;
  FirebaseAuthException? reauthError;
  FirebaseAuthException? deleteError;
  AuthCredential? reauthCredential;
}

// MockUser (firebase_auth_mocks) itself has mutable fields; this subclass
// adds none.
// ignore: must_be_immutable
class _RecordingUser extends MockUser {
  _RecordingUser(this.script)
    : super(uid: 'alice', email: 'alice@example.test', isEmailVerified: true);

  final _UserScript script;

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential? credential,
  ) async {
    script.log.add('reauthenticate');
    script.reauthCredential = credential;
    final error = script.reauthError;
    if (error != null) throw error;
    return super.reauthenticateWithCredential(credential);
  }

  @override
  Future<void> delete() async {
    final error = script.deleteError;
    if (error != null) throw error;
    script.log.add('authDelete');
  }
}

class _FakeCleaner implements AccountDataCleaner {
  _FakeCleaner(this.log);

  final List<String> log;
  String? failOnceAt;
  String? unexpectedErrorAt;

  Future<void> _step(String name, String uid) async {
    if (failOnceAt == name) {
      failOnceAt = null;
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
    if (unexpectedErrorAt == name) {
      throw StateError('document data: secret notes');
    }
    log.add('$name:$uid');
  }

  @override
  Future<void> deleteProfileAndUsername(String uid) => _step('profile', uid);
  @override
  Future<void> deleteFollows(String uid) => _step('follows', uid);
  @override
  Future<void> deletePublicMedia(String uid) => _step('publicMedia', uid);
  @override
  Future<void> deletePrivateMedia(String uid) => _step('privateMedia', uid);
  @override
  Future<void> deleteDevices(String uid) => _step('devices', uid);
  @override
  Future<void> deleteUserDocument(String uid) => _step('userDocument', uid);
}
