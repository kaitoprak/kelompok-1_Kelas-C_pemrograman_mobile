import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/firestore_media_repository.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/providers/app_providers.dart';

/// A document exactly as MediaEntry.toMap() stores it (without 'id').
Map<String, dynamic> _valid({
  String title = 'Dune',
  int updatedAt = 1700000001000,
}) => {
  ...MediaEntry(
    type: MediaType.book,
    title: title,
    status: MediaStatus.currentlyReading,
    createdAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAt),
  ).toMap(),
}..remove('id');

void main() {
  group('parseMediaDocuments', () {
    test('reads all valid documents, newest first', () {
      final result = parseMediaDocuments([
        ('a', _valid(title: 'Old', updatedAt: 1000)),
        ('b', _valid(title: 'New', updatedAt: 3000)),
        ('c', _valid(title: 'Mid', updatedAt: 2000)),
      ]);
      expect(result.skipped, isEmpty);
      expect(result.entries.map((e) => e.title), ['New', 'Mid', 'Old']);
      expect(result.entries.map((e) => e.id), ['b', 'c', 'a']);
    });

    test('skips one broken document among valid ones', () {
      final result = parseMediaDocuments([
        ('a', _valid(title: 'Dune')),
        ('broken', {..._valid(), 'status': 'reading'}),
        ('c', _valid(title: 'Emma')),
      ]);
      expect(result.entries.map((e) => e.title), containsAll(['Dune', 'Emma']));
      expect(result.entries, hasLength(2));
      expect(result.skipped.single.id, 'broken');
      expect(result.skipped.single.problem, contains("'status'"));
    });

    test('skips several broken documents', () {
      final result = parseMediaDocuments([
        ('x1', {..._valid(), 'type': 'podcast'}),
        ('ok', _valid()),
        ('x2', {..._valid(), 'total_pages': '12'}),
        ('x3', {..._valid(), 'rating': 'five'}),
      ]);
      expect(result.entries.single.id, 'ok');
      expect(result.skipped.map((s) => s.id), ['x1', 'x2', 'x3']);
    });

    test('reports a missing required field', () {
      final result = parseMediaDocuments([
        ('a', _valid()..remove('title')),
        ('b', _valid()..remove('type')),
        ('c', _valid()..remove('status')),
      ]);
      expect(result.entries, isEmpty);
      expect(result.skipped.map((s) => s.problem), [
        "field 'title' is missing or null",
        "field 'type' is missing or null",
        "field 'status' is missing or null",
      ]);
    });

    test('reports wrong types', () {
      final result = parseMediaDocuments([
        ('a', {..._valid(), 'title': 42}),
        ('b', {..._valid(), 'notes': true}),
        ('c', {..._valid(), 'release_year': 1965.5}),
        ('d', {..._valid(), 'started_at': true}),
        ('e', {..._valid(), 'visibility': 'friends'}),
      ]);
      expect(result.entries, isEmpty);
      expect(result.skipped.map((s) => s.problem), [
        "field 'title' has the wrong type",
        "field 'notes' has the wrong type",
        "field 'release_year' has the wrong type",
        "field 'started_at' has the wrong type",
        "field 'visibility' has an unknown value",
      ]);
    });

    test('rejects nulls where a value is required, accepts optional '
        'nulls', () {
      final result = parseMediaDocuments([
        ('nullTitle', {..._valid(), 'title': null}),
        ('emptyTitle', {..._valid(), 'title': '  '}),
        (
          'optionalNulls',
          {
            ..._valid(),
            'rating': null,
            'release_year': null,
            'image_path': null,
            'started_at': null,
            'notes': null,
            'visibility': null,
          },
        ),
      ]);
      expect(result.entries.single.id, 'optionalNulls');
      expect(result.entries.single.notes, '');
      expect(result.entries.single.visibility, MediaVisibility.private);
      expect(result.skipped.map((s) => s.id), ['nullTitle', 'emptyTitle']);
    });

    test('an empty collection gives an empty shelf', () {
      final result = parseMediaDocuments(const []);
      expect(result.entries, isEmpty);
      expect(result.skipped, isEmpty);
    });

    test('reads Firestore timestamps edited in the console', () {
      final result = parseMediaDocuments([
        (
          'a',
          {
            ..._valid(),
            'updated_at': Timestamp.fromMillisecondsSinceEpoch(5000),
          },
        ),
      ]);
      expect(result.entries.single.updatedAt.millisecondsSinceEpoch, 5000);
    });

    test('problem messages never contain field values', () {
      final result = parseMediaDocuments([
        ('a', {..._valid(), 'status': 'my secret diary'}),
      ]);
      expect(result.skipped.single.problem, isNot(contains('secret')));
    });

    test('documents with equal dates keep a stable order', () {
      final result = parseMediaDocuments([
        ('b', _valid(updatedAt: 1000)),
        ('a', _valid(updatedAt: 1000)),
      ]);
      expect(result.entries.map((e) => e.id), ['a', 'b']);
    });
  });

  group('FirestoreMediaRepository.getAll', () {
    late FakeFirebaseFirestore firestore;
    late FirestoreMediaRepository repository;

    setUp(() {
      firestore = FakeFirebaseFirestore();
      repository = FirestoreMediaRepository(
        firestore,
        MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'alice')),
      );
    });

    test(
      'returns valid entries and leaves broken documents untouched',
      () async {
        final media = firestore.collection('users/alice/media');
        await media.doc('ok1').set(_valid(title: 'Dune', updatedAt: 2000));
        await media.doc('bad').set({..._valid(), 'type': 'podcast'});
        await media.doc('ok2').set(_valid(title: 'Emma', updatedAt: 3000));

        final entries = await repository.getAll();
        expect(entries.map((e) => e.title), ['Emma', 'Dune']);

        // Not rewritten or deleted.
        final bad = await media.doc('bad').get();
        expect(bad.data()?['type'], 'podcast');
      },
    );

    test('returns documents that lack updated_at (no orderBy drop)', () async {
      await firestore
          .collection('users/alice/media')
          .doc('legacy')
          .set(_valid()..remove('updated_at'));
      final entries = await repository.getAll();
      expect(entries.single.id, 'legacy');
    });

    test('an empty shelf', () async {
      expect(await repository.getAll(), isEmpty);
    });

    test('getById returns null for a broken document', () async {
      await firestore.collection('users/alice/media').doc('bad').set({
        'title': 'No type',
      });
      expect(await repository.getById('bad'), isNull);
    });

    test('only reads the signed-in user shelf', () async {
      await firestore.collection('users/bob/media').doc('b1').set(_valid());
      expect(await repository.getAll(), isEmpty);
    });
  });

  test('a Firestore connection failure surfaces as an error state', () async {
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => Stream<User?>.value(MockUser(uid: 'alice')),
        ),
        mediaRepositoryProvider.overrideWithValue(_OfflineRepository()),
      ],
    );
    addTearDown(container.dispose);
    final error = Completer<Object>();
    final subscription = container.listen(mediaEntriesProvider, (_, next) {
      if (next.hasError && !error.isCompleted) error.complete(next.error!);
    }, fireImmediately: true);
    addTearDown(subscription.close);

    final thrown = await error.future.timeout(const Duration(seconds: 5));
    expect(thrown, isA<FirebaseException>());
    expect((thrown as FirebaseException).code, 'unavailable');
    expect(container.read(mediaEntriesProvider).hasError, isTrue);
  });
}

class _OfflineRepository implements FirestoreMediaRepository {
  @override
  Future<List<MediaEntry>> getAll() async => throw FirebaseException(
    plugin: 'cloud_firestore',
    code: 'unavailable',
    message: 'The service is currently unavailable.',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
