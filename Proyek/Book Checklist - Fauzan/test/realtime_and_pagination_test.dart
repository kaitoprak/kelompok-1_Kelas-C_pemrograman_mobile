import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:my_shelf/data/media_shelf_watcher.dart';
import 'package:my_shelf/data/social_repository.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/domain/social_models.dart';
import 'package:my_shelf/features/barcode_scanner_screen.dart';
import 'package:my_shelf/features/shell/sync_status_banner.dart';
import 'package:my_shelf/providers/app_providers.dart';
import 'package:my_shelf/providers/social_providers.dart';

import '../integration_test/support/fake_social_repository.dart';

Map<String, dynamic> _doc(String title, int updatedAt) => {
  ...MediaEntry(
    type: MediaType.book,
    title: title,
    status: MediaStatus.wantToRead,
    createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAt),
  ).toMap(),
}..remove('id');

ShelfSnapshot _snapshot({
  bool fromCache = false,
  Set<String> pending = const {},
}) => ShelfSnapshot(
  entries: const [],
  skipped: const [],
  fromCache: fromCache,
  pendingIds: pending,
);

void main() {
  group('sync status', () {
    test('maps the live shelf to what the user sees', () {
      expect(syncStatusFor(null), ShelfSyncStatus.unknown);
      expect(syncStatusFor(_snapshot()), ShelfSyncStatus.synced);
      expect(
        syncStatusFor(_snapshot(fromCache: true)),
        ShelfSyncStatus.offline,
      );
      expect(
        syncStatusFor(_snapshot(fromCache: true, pending: {'e1'})),
        ShelfSyncStatus.pending,
        reason: 'unconfirmed writes are never shown as saved',
      );
      expect(syncStatusFor(_snapshot(), hasError: true), ShelfSyncStatus.error);
    });

    test('the banner shows only when not confirmed by the server', () {
      expect(syncBannerContent(ShelfSyncStatus.synced), isNull);
      expect(syncBannerContent(ShelfSyncStatus.unknown), isNull);
      expect(
        syncBannerContent(ShelfSyncStatus.pending)?.message,
        startsWith('Saving changes'),
      );
      expect(
        syncBannerContent(ShelfSyncStatus.offline)?.message,
        startsWith('Offline'),
      );
      expect(
        syncBannerContent(ShelfSyncStatus.error)?.message,
        contains('could not sync'),
      );
    });

    testWidgets('the banner widget follows the status', (tester) async {
      Future<void> pump(ShelfSyncStatus status) => tester.pumpWidget(
        ProviderScope(
          overrides: [shelfSyncStatusProvider.overrideWithValue(status)],
          child: const MaterialApp(home: Scaffold(body: SyncStatusBanner())),
        ),
      );
      await pump(ShelfSyncStatus.synced);
      expect(find.byIcon(Icons.cloud_off_outlined), findsNothing);
      await pump(ShelfSyncStatus.offline);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
      await pump(ShelfSyncStatus.error);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('MediaShelfWatcher', () {
    test(
      'streams the shelf, skips broken documents, follows changes',
      () async {
        final firestore = FakeFirebaseFirestore();
        final media = firestore.collection('users/alice/media');
        await media.doc('a').set(_doc('Dune', 1000));
        await media.doc('broken').set({'title': 'No type'});

        final stream = MediaShelfWatcher(firestore).watch('alice');
        final iterator = StreamIterator(stream);
        expect(await iterator.moveNext(), isTrue);
        expect(iterator.current.entries.map((e) => e.title), ['Dune']);
        expect(iterator.current.skipped.single.id, 'broken');

        // A change made elsewhere (another device) arrives without a refresh.
        await media.doc('b').set(_doc('Emma', 2000));
        expect(await iterator.moveNext(), isTrue);
        expect(iterator.current.entries.map((e) => e.title), ['Emma', 'Dune']);
        await iterator.cancel();
      },
    );

    test('the live shelf updates MediaEntriesController', () async {
      final firestore = FakeFirebaseFirestore();
      final media = firestore.collection('users/alice/media');
      await media.doc('a').set(_doc('Dune', 1000));
      final container = ProviderContainer(
        overrides: [
          shelfRealtimeEnabledProvider.overrideWithValue(true),
          firebaseFirestoreProvider.overrideWithValue(firestore),
          authStateProvider.overrideWith(
            (ref) => Stream<User?>.value(MockUser(uid: 'alice')),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(mediaEntriesProvider, (_, _) {});
      await container.read(authStateProvider.future);
      final first = await container.read(mediaEntriesProvider.future);
      expect(first.map((e) => e.title), ['Dune']);

      await media.doc('b').set(_doc('Emma', 2000));
      await pumpEventQueue();
      expect(
        container.read(mediaEntriesProvider).requireValue.map((e) => e.title),
        ['Emma', 'Dune'],
      );
      expect(container.read(shelfSyncStatusProvider), ShelfSyncStatus.synced);

      // Signing out ends the subscription (no leak): the shelf empties.
      container.dispose();
    });
  });

  group('public shelf pagination', () {
    late FakeFirebaseFirestore firestore;
    late FirestoreSocialRepository repository;

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      repository = FirestoreSocialRepository(
        firestore,
        MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'me')),
      );
      for (var i = 0; i < 65; i++) {
        await firestore.collection('public_media').doc('bob_$i').set({
          'owner_id': 'bob',
          'type': 'book',
          'title': 'Book $i',
          'shared_at': Timestamp.fromMillisecondsSinceEpoch(1000000 + i),
        });
      }
      await firestore.collection('public_media').doc('cara_1').set({
        'owner_id': 'cara',
        'type': 'book',
        'title': 'Not bob',
        'shared_at': Timestamp.fromMillisecondsSinceEpoch(9999999),
      });
    });

    test('pages follow shared_at with no duplicates or gaps', () async {
      final titles = <String>[];
      PublicShelfCursor? cursor;
      var pages = 0;
      do {
        final page = await repository.publicShelfPage('bob', after: cursor);
        titles.addAll(page.entries.map((e) => e.title));
        cursor = page.next;
        pages++;
      } while (cursor != null && pages < 10);

      expect(pages, 3);
      expect(titles, hasLength(65));
      expect(titles.toSet(), hasLength(65));
      expect(titles.first, 'Book 64');
      expect(titles.last, 'Book 0');
      expect(titles, isNot(contains('Not bob')));
    });

    test('a short shelf is a single page', () async {
      final page = await repository.publicShelfPage('cara');
      expect(page.entries.single.title, 'Not bob');
      expect(page.next, isNull);
    });
  });

  group('PublicShelfController', () {
    PublicMediaEntry entry(int i) => PublicMediaEntry(
      id: 'bob_$i',
      ownerId: 'bob',
      type: MediaType.book,
      title: 'Book $i',
    );

    test('loads more pages, never repeating an entry', () async {
      final social = FakeSocialRepository(currentUid: 'me')
        ..publicEntries.addAll([for (var i = 0; i < 45; i++) entry(i)]);
      final container = ProviderContainer(
        overrides: [socialRepositoryProvider.overrideWithValue(social)],
      );
      addTearDown(container.dispose);
      final provider = publicShelfPagesProvider('bob');
      container.listen(provider, (_, _) {});

      var state = await container.read(provider.future);
      expect(state.entries, hasLength(30));
      expect(state.hasMore, isTrue);

      await container.read(provider.notifier).loadMore();
      state = container.read(provider).requireValue;
      expect(state.entries, hasLength(45));
      expect(state.entries.map((e) => e.id).toSet(), hasLength(45));
      expect(state.hasMore, isFalse);

      // At the end, loading more is a no-op.
      await container.read(provider.notifier).loadMore();
      expect(container.read(provider).requireValue.entries, hasLength(45));
    });

    test('a failed page keeps what is shown and can be retried', () async {
      final social = FakeSocialRepository(currentUid: 'me')
        ..publicEntries.addAll([for (var i = 0; i < 40; i++) entry(i)]);
      final container = ProviderContainer(
        overrides: [socialRepositoryProvider.overrideWithValue(social)],
      );
      addTearDown(container.dispose);
      final provider = publicShelfPagesProvider('bob');
      container.listen(provider, (_, _) {});
      await container.read(provider.future);

      social.failWith = StateError('offline');
      await container.read(provider.notifier).loadMore();
      var state = container.read(provider).requireValue;
      expect(state.loadMoreFailed, isTrue);
      expect(state.entries, hasLength(30));

      social.failWith = null;
      await container.read(provider.notifier).loadMore();
      state = container.read(provider).requireValue;
      expect(state.loadMoreFailed, isFalse);
      expect(state.entries, hasLength(40));
    });
  });

  group('ScannerErrorView', () {
    Future<void> pump(
      WidgetTester tester,
      MobileScannerErrorCode code,
      List<String> log,
    ) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScannerErrorView(
            errorCode: code,
            onRetry: () => log.add('retry'),
            onClose: () => log.add('close'),
          ),
        ),
      ),
    );

    testWidgets('a denied camera explains how to allow it', (tester) async {
      final log = <String>[];
      await pump(tester, MobileScannerErrorCode.permissionDenied, log);
      expect(find.text('Camera access is off'), findsOneWidget);
      expect(find.textContaining('Settings'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.tap(find.text('Enter manually'));
      expect(log, ['retry', 'close']);
    });

    testWidgets('an unsupported device offers manual entry only', (
      tester,
    ) async {
      await pump(tester, MobileScannerErrorCode.unsupported, []);
      expect(find.text('Scanning is not available'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      expect(find.text('Enter manually'), findsOneWidget);
    });
  });
}
