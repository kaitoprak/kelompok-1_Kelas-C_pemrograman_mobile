import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_shelf/data/social_repository.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/domain/social_models.dart';
import 'package:my_shelf/features/edit_entry_screen.dart';
import 'package:my_shelf/features/search_screen.dart';
import 'package:my_shelf/features/social/social_widgets.dart';
import 'package:my_shelf/features/social/user_profile_screen.dart';
import 'package:my_shelf/providers/app_providers.dart';
import 'package:my_shelf/providers/social_providers.dart';

import '../integration_test/support/fake_social_repository.dart';
import '../integration_test/support/user_journey.dart' show FakeUser;

/// Same uid as the signed-in [FakeUser], like in the real app.
final _me = FakeUser().uid;

const _bob = UserProfile(uid: 'bob', username: 'bob_reads', displayName: 'Bob');
const _dune = PublicMediaEntry(
  id: 'bob_1',
  ownerId: 'bob',
  type: MediaType.movie,
  title: 'Dune',
  creator: 'Denis Villeneuve',
  releaseYear: 2021,
  durationMinutes: 155,
);
const _book = PublicMediaEntry(
  id: 'bob_2',
  ownerId: 'bob',
  type: MediaType.book,
  title: 'Piranesi',
  creator: 'Susanna Clarke',
);

class _EmptyShelf extends MediaEntriesController {
  @override
  Future<List<MediaEntry>> build() async => const [];
}

void main() {
  group('usernames', () {
    test('are normalized from user input', () {
      expect(normalizeUsername('  @Bob_Reads '), 'bob_reads');
    });

    test('must be 3-20 lowercase letters, digits, or underscores', () {
      expect(usernameError('bob'), isNull);
      expect(usernameError('a_1_b_2'), isNull);
      expect(usernameError('ab'), isNotNull);
      expect(usernameError('a' * 21), isNotNull);
      expect(usernameError('bob reads'), isNotNull);
      expect(usernameError('bob-reads'), isNotNull);
    });
  });

  group('PublicMediaEntry.tryParse', () {
    test('reads a public_media document', () {
      final entry = PublicMediaEntry.tryParse('bob_1', {
        'owner_id': 'bob',
        'type': 'series',
        'title': ' Dark ',
        'release_year': 2017,
        'total_seasons': 3,
      });
      expect(entry?.title, 'Dark');
      expect(entry?.type, MediaType.series);
      expect(entry?.releaseYear, 2017);
      expect(entry?.totalSeasons, 3);
    });

    test('skips malformed documents instead of throwing', () {
      expect(PublicMediaEntry.tryParse('x', {'title': 'No owner'}), isNull);
      expect(
        PublicMediaEntry.tryParse('x', {
          'owner_id': 'bob',
          'type': 'podcast',
          'title': 'Unknown type',
        }),
        isNull,
      );
    });

    test('becomes a new, unsaved entry for my shelf', () {
      final entry = _dune.toNewEntry(now: DateTime(2026, 1, 1));
      expect(entry.id, isNull);
      expect(entry.title, 'Dune');
      expect(entry.durationMinutes, 155);
      expect(entry.visibility, MediaVisibility.private);
    });
  });

  test('chunked splits lists for Firestore "in" queries', () {
    expect(chunked([1, 2, 3, 4, 5], 2), [
      [1, 2],
      [3, 4],
      [5],
    ]);
    expect(chunked(<int>[], 30), isEmpty);
  });

  group('social screens', () {
    late FakeSocialRepository social;

    setUp(() {
      social = FakeSocialRepository(currentUid: _me);
      social.profiles['bob'] = _bob;
      social.publicEntries.addAll([_dune, _book]);
    });

    Future<void> pumpApp(WidgetTester tester, String location) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: location,
        routes: [
          GoRoute(
            path: '/search',
            builder: (_, state) => SearchScreen(
              initialScope: SearchScope.values
                  .asNameMap()[state.uri.queryParameters['scope']],
            ),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, _) => const Scaffold(
              body: SingleChildScrollView(child: ProfileSocialSection()),
            ),
          ),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(
              body: SingleChildScrollView(child: FollowingFeedSection()),
            ),
          ),
          GoRoute(
            path: '/user/:uid',
            builder: (_, state) =>
                UserProfileScreen(uid: state.pathParameters['uid']!),
            routes: [
              GoRoute(
                path: 'followers',
                builder: (_, state) => FollowListScreen(
                  uid: state.pathParameters['uid']!,
                  kind: FollowListKind.followers,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/entry/new/:type',
            builder: (_, state) => EditEntryScreen(
              type: MediaType.values.byName(state.pathParameters['type']!),
              entry: state.extra as MediaEntry?,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => Stream<User?>.value(FakeUser()),
            ),
            mediaEntriesProvider.overrideWith(_EmptyShelf.new),
            socialRepositoryProvider.overrideWithValue(social),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('find a person, open their profile, and follow them', (
      tester,
    ) async {
      await pumpApp(tester, '/search?scope=people');
      expect(find.text('Find people'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '@Bo');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('@bob_reads'), findsOneWidget);

      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '@bob_reads'), findsOneWidget);
      expect(find.text('0 followers'), findsOneWidget);

      await tester.tap(find.text('Follow'));
      await tester.pumpAndSettle();
      expect(social.follows, contains((_me, 'bob')));
      expect(find.text('Following'), findsOneWidget);
      expect(find.text('1 followers'), findsOneWidget);

      await tester.tap(find.text('Following'));
      await tester.pumpAndSettle();
      expect(social.follows, isEmpty);
      expect(find.text('Follow'), findsOneWidget);
    });

    testWidgets('shows "No people found" for unknown usernames', (
      tester,
    ) async {
      await pumpApp(tester, '/search?scope=people');
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('No people found'), findsOneWidget);
    });

    testWidgets('people search shows a friendly error when offline', (
      tester,
    ) async {
      social.failWith = StateError('offline');
      await pumpApp(tester, '/search?scope=people');
      await tester.enterText(find.byType(TextField).first, 'bob');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.textContaining('internet connection'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('public shelf filters by type and copies items to my shelf', (
      tester,
    ) async {
      await pumpApp(tester, '/user/bob');
      expect(find.text('Dune'), findsOneWidget);
      expect(find.text('Piranesi'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Books'));
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsNothing);
      expect(find.text('Piranesi'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dune'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to my shelf'));
      await tester.pumpAndSettle();

      expect(find.text('Add movie'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Dune'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '155'), findsOneWidget);
    });

    testWidgets('own profile shows Edit profile instead of Follow', (
      tester,
    ) async {
      social.profiles[_me] = UserProfile(
        uid: _me,
        username: 'me_me',
        displayName: 'Me',
      );
      await pumpApp(tester, '/user/$_me');
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Follow'), findsNothing);
      expect(
        find.text("Set an item's visibility to Public to show it here."),
        findsOneWidget,
      );
    });

    testWidgets('creating a profile rejects taken usernames', (tester) async {
      await pumpApp(tester, '/profile');
      await tester.tap(find.text('Create your public profile'));
      await tester.pumpAndSettle();

      final username = find.widgetWithText(TextFormField, 'Username');
      await tester.enterText(username, 'BOB_READS');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('@bob_reads is already taken'), findsOneWidget);

      await tester.enterText(username, 'x');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Use at least 3 characters'), findsOneWidget);

      await tester.enterText(username, 'Reader_One');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Display name'),
        'Reader One',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(social.profiles[_me]?.username, 'reader_one');
      expect(find.text('@reader_one'), findsOneWidget);
      expect(find.text('Followers'), findsOneWidget);
    });

    testWidgets('home feed appears only for people I follow', (tester) async {
      await pumpApp(tester, '/home');
      expect(find.text('From people you follow'), findsNothing);
    });

    testWidgets('home feed lists public items from people I follow', (
      tester,
    ) async {
      social.follows.add((_me, 'bob'));
      await pumpApp(tester, '/home');
      expect(find.text('From people you follow'), findsOneWidget);
      expect(find.text('Dune'), findsOneWidget);
      expect(find.textContaining('shared by @bob_reads'), findsWidgets);
    });

    testWidgets('followers list links to profiles', (tester) async {
      social.profiles[_me] = UserProfile(
        uid: _me,
        username: 'me_me',
        displayName: 'Me',
      );
      social.follows.add((_me, 'bob'));
      await pumpApp(tester, '/user/bob/followers');
      expect(find.text('Me (you)'), findsOneWidget);
    });
  });
}
