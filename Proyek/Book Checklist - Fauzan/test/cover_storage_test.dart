import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/cover_storage.dart';
import 'package:my_shelf/data/firestore_media_repository.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/providers/app_providers.dart';

const _bucket = 'test-bucket';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, //
]);
final _webp = Uint8List.fromList([
  ...ascii.encode('RIFF'),
  0, 0, 0, 0, //
  ...ascii.encode('WEBP'),
  1,
]);
final _gif = Uint8List.fromList(ascii.encode('GIF89a......'));

String _url(String path, {String bucket = _bucket}) =>
    'https://firebasestorage.googleapis.com/v0/b/$bucket/o/'
    '${Uri.encodeComponent(path)}?alt=media&token=abc';

class _FakeCoverStore implements CoverStore {
  final Map<String, String> objects = {}; // path -> content type
  final List<String> deleted = [];
  Object? uploadError;

  @override
  Future<String> upload(String path, Uint8List bytes, String type) async {
    final error = uploadError;
    if (error != null) throw error;
    objects[path] = type;
    return _url(path);
  }

  @override
  Future<void> delete(String path) async {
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
      storagePathFromDownloadUrl(url, bucket: _bucket);
}

void main() {
  group('detectImageMimeType', () {
    test('recognizes JPEG, PNG and WebP by their bytes', () {
      expect(detectImageMimeType(_jpeg), 'image/jpeg');
      expect(detectImageMimeType(_png), 'image/png');
      expect(detectImageMimeType(_webp), 'image/webp');
    });

    test('rejects other or truncated data', () {
      expect(detectImageMimeType(_gif), isNull);
      expect(detectImageMimeType(Uint8List(0)), isNull);
      expect(detectImageMimeType(Uint8List.fromList([0xFF, 0xD8])), isNull);
      expect(
        detectImageMimeType(Uint8List.fromList(utf8.encode('<svg></svg>'))),
        isNull,
      );
    });
  });

  group('storagePathFromDownloadUrl', () {
    test('reads the object path of this bucket', () {
      expect(
        storagePathFromDownloadUrl(
          _url('users/alice/covers/a.jpg'),
          bucket: _bucket,
        ),
        'users/alice/covers/a.jpg',
      );
    });

    test('ignores other buckets, hosts and non-URLs', () {
      for (final value in [
        _url('users/alice/covers/a.jpg', bucket: 'other-bucket'),
        'https://covers.openlibrary.org/b/id/1-L.jpg',
        'http://firebasestorage.googleapis.com/v0/b/$_bucket/o/x.jpg',
        '/data/user/0/app/covers/cover_1.jpg',
        'data:image/jpeg;base64,AAAA',
        _url('users/alice/../bob/covers/a.jpg'),
      ]) {
        expect(
          storagePathFromDownloadUrl(value, bucket: _bucket),
          isNull,
          reason: value,
        );
      }
    });
  });

  group('CoverStorage', () {
    late _FakeCoverStore store;
    String? uid;
    late CoverStorage covers;

    setUp(() {
      store = _FakeCoverStore();
      uid = 'alice';
      covers = CoverStorage(
        store,
        currentUid: () => uid,
        newId: () => 'Ab3dEf6hIj9kLm2nOp5q',
      );
    });

    test('uploads to users/{uid}/covers with a generated name', () async {
      final url = await covers.upload(_png);
      expect(store.objects, {
        'users/alice/covers/Ab3dEf6hIj9kLm2nOp5q.png': 'image/png',
      });
      expect(covers.isOwnCover(url), isTrue);
    });

    test('the content type comes from the bytes, not the picker', () async {
      await covers.upload(_webp);
      expect(store.objects.values.single, 'image/webp');
      expect(store.objects.keys.single, endsWith('.webp'));
    });

    test('rejects empty, too large and unsupported files', () async {
      await expectLater(
        covers.upload(Uint8List(0)),
        throwsA(isA<CoverValidationException>()),
      );
      final tooLarge = Uint8List(CoverRules.maxBytes + 1)..setAll(0, _jpeg);
      await expectLater(
        covers.upload(tooLarge),
        throwsA(isA<CoverValidationException>()),
      );
      await expectLater(
        covers.upload(_gif),
        throwsA(isA<CoverValidationException>()),
      );
      expect(store.objects, isEmpty);
    });

    test('a file of exactly 2 MB is accepted', () async {
      final atLimit = Uint8List(CoverRules.maxBytes)..setAll(0, _jpeg);
      await covers.upload(atLimit);
      expect(store.objects, hasLength(1));
    });

    test('needs a signed-in user', () async {
      uid = null;
      await expectLater(covers.upload(_jpeg), throwsStateError);
    });

    test('deletes only covers in the signed-in user own folder', () async {
      final own = _url('users/alice/covers/Ab3dEf6hIj9kLm2nOp5q.jpg');
      await covers.deleteIfOwned(own);
      expect(store.deleted, ['users/alice/covers/Ab3dEf6hIj9kLm2nOp5q.jpg']);

      store.deleted.clear();
      for (final foreign in [
        _url('users/bob/covers/Ab3dEf6hIj9kLm2nOp5q.jpg'),
        _url('users/alice/other/Ab3dEf6hIj9kLm2nOp5q.jpg'),
        _url('users/alice/covers/not-generated.jpg'),
        _url('users/alice/covers/Ab3dEf6hIj9kLm2nOp5q.jpg', bucket: 'x'),
        'https://covers.openlibrary.org/b/id/1-L.jpg',
        '/data/user/0/app/covers/cover_1.jpg',
        null,
      ]) {
        await covers.deleteIfOwned(foreign);
        expect(covers.isOwnCover(foreign), isFalse, reason: foreign);
      }
      expect(store.deleted, isEmpty);
    });

    test('deleteAllCovers removes the user folder only', () async {
      store.objects
        ..['users/alice/covers/a.jpg'] = 'image/jpeg'
        ..['users/alice/covers/b.png'] = 'image/png'
        ..['users/bob/covers/c.jpg'] = 'image/jpeg';
      await covers.deleteAllCovers('alice');
      expect(store.objects.keys, ['users/bob/covers/c.jpg']);
      await expectLater(covers.deleteAllCovers('alice'), completes);
    });

    group('migrateLegacy', () {
      test('uploads a data: URI cover saved by an older version', () async {
        final legacy = 'data:image/jpeg;base64,${base64Encode(_jpeg)}';
        final url = await covers.migrateLegacy(legacy);
        expect(url, isNotNull);
        expect(covers.isOwnCover(url), isTrue);
      });

      test('leaves values it cannot or need not migrate', () async {
        expect(await covers.migrateLegacy(null), isNull);
        expect(await covers.migrateLegacy(''), isNull);
        expect(
          await covers.migrateLegacy(_url('users/alice/covers/a.jpg')),
          isNull,
        );
        expect(
          await covers.migrateLegacy('/no/such/file/on/this/device.jpg'),
          isNull,
        );
        expect(
          await covers.migrateLegacy('https://covers.openlibrary.org/x.jpg'),
          isNull,
        );
        expect(store.objects, isEmpty);
      });
    });
  });

  group('MediaEntriesController cover cleanup', () {
    late _FakeCoverStore store;
    late _Repository repository;
    late ProviderContainer container;

    final oldCover = _url('users/alice/covers/Old00000000000000000.jpg');
    final newCover = _url('users/alice/covers/New00000000000000000.jpg');

    MediaEntry entry({String? imagePath}) => MediaEntry(
      id: 'e1',
      type: MediaType.book,
      title: 'Dune',
      status: MediaStatus.currentlyReading,
      imagePath: imagePath,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    setUp(() async {
      store = _FakeCoverStore()
        ..objects['users/alice/covers/Old00000000000000000.jpg'] = 'image/jpeg'
        ..objects['users/alice/covers/New00000000000000000.jpg'] = 'image/jpeg';
      repository = _Repository([entry(imagePath: oldCover)]);
      container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
          mediaRepositoryProvider.overrideWithValue(repository),
          coverStorageProvider.overrideWithValue(
            CoverStorage(store, currentUid: () => 'alice'),
          ),
          mediaEntriesProvider.overrideWith(
            () => _SeededController(repository),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(mediaEntriesProvider.future);
    });

    test('the old cover is deleted only after the new one is saved', () async {
      final pending = Completer<void>();
      repository.saveGate = pending.future;
      final save = container
          .read(mediaEntriesProvider.notifier)
          .save(entry(imagePath: newCover));
      await pumpEventQueue();
      expect(store.deleted, isEmpty, reason: 'nothing deleted before saving');

      pending.complete();
      await save;
      await pumpEventQueue();
      expect(store.deleted, ['users/alice/covers/Old00000000000000000.jpg']);
    });

    test('a failed save removes the newly uploaded cover and keeps the old '
        'one', () async {
      repository.saveError = StateError('offline');
      await expectLater(
        container
            .read(mediaEntriesProvider.notifier)
            .save(entry(imagePath: newCover)),
        throwsStateError,
      );
      await pumpEventQueue();
      expect(store.deleted, ['users/alice/covers/New00000000000000000.jpg']);
      expect(
        store.objects.keys,
        contains('users/alice/covers/Old00000000000000000.jpg'),
      );
    });

    test('saving without changing the cover deletes nothing', () async {
      await container
          .read(mediaEntriesProvider.notifier)
          .save(entry(imagePath: oldCover));
      await pumpEventQueue();
      expect(store.deleted, isEmpty);
    });

    test('deleting the entry deletes its cover', () async {
      await container.read(mediaEntriesProvider.notifier).delete('e1');
      await pumpEventQueue();
      expect(store.deleted, ['users/alice/covers/Old00000000000000000.jpg']);
    });

    test('a failing cover delete does not fail the entry delete', () async {
      store.objects.clear();
      final failing = _FailingDeleteStore();
      final c = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
          mediaRepositoryProvider.overrideWithValue(repository),
          coverStorageProvider.overrideWithValue(
            CoverStorage(failing, currentUid: () => 'alice'),
          ),
          mediaEntriesProvider.overrideWith(
            () => _SeededController(repository),
          ),
        ],
      );
      addTearDown(c.dispose);
      await c.read(mediaEntriesProvider.future);
      await expectLater(
        c.read(mediaEntriesProvider.notifier).delete('e1'),
        completes,
      );
      await pumpEventQueue();
      expect(c.read(mediaEntriesProvider).requireValue, isEmpty);
    });
  });
}

class _FailingDeleteStore extends _FakeCoverStore {
  @override
  Future<void> delete(String path) async => throw StateError('offline');
}

/// Starts with the repository contents even though no user is signed in.
class _SeededController extends MediaEntriesController {
  _SeededController(this._repository);

  final _Repository _repository;

  @override
  Future<List<MediaEntry>> build() => _repository.getAll();
}

class _Repository implements FirestoreMediaRepository {
  _Repository(List<MediaEntry> entries) : _entries = [...entries];

  final List<MediaEntry> _entries;
  Future<void>? saveGate;
  Object? saveError;

  @override
  String newEntryId() => 'new';

  @override
  Future<List<MediaEntry>> getAll() async => List.of(_entries);

  @override
  Future<MediaEntry?> getById(String id) async =>
      _entries.where((e) => e.id == id).firstOrNull;

  @override
  Future<MediaEntry> save(MediaEntry entry, {bool wasPublic = false}) async {
    await saveGate;
    final error = saveError;
    if (error != null) throw error;
    _entries
      ..removeWhere((e) => e.id == entry.id)
      ..add(entry);
    return entry;
  }

  @override
  Future<void> delete(String id, {bool wasPublic = false}) async =>
      _entries.removeWhere((e) => e.id == id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
