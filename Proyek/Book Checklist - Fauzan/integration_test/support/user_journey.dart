// Shared end-to-end scenario for MyShelf.
//
// The same journey runs in two places:
//  * `integration_test/app_test.dart` - on a real device/desktop via
//    `flutter test integration_test`.
//  * `test/app_flow_integration_test.dart` - headless, as part of `flutter test`.
//
// It drives the real `MyShelfApp` (router, shell, screens) but swaps the
// outside world for deterministic fakes: a signed-in user instead of Firebase
// Auth, an in-memory shelf and social graph instead of Firestore, and a mocked
// HTTP client instead of Open Library / TMDB / TVmaze. No accounts, network, or emulators
// are needed, so the run is reproducible on any machine.

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_shelf/app.dart';
import 'package:my_shelf/data/media_catalog_service.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/providers/app_providers.dart';
import 'package:my_shelf/providers/social_providers.dart';

import 'fake_social_repository.dart';

/// A query the fake catalog treats as "the device is offline".
const offlineQuery = 'Offline check';

class FakeUser extends Fake implements User {
  @override
  String get uid => 'e2e-user';

  @override
  String? get displayName => 'E2E Reader';

  @override
  String? get email => 'e2e-reader@example.test';

  /// A verified account, so the journey can use social features (they are
  /// gated on email verification; see EmailVerificationController).
  @override
  bool get emailVerified => true;
}

/// Keeps the shelf in memory instead of Firestore.
class InMemoryMediaEntriesController extends MediaEntriesController {
  final List<MediaEntry> _items = [];

  @override
  Future<List<MediaEntry>> build() async => List.unmodifiable(_items);

  @override
  Future<MediaEntry> save(MediaEntry entry) async {
    final saved = entry.copyWith(id: entry.id ?? 'entry-${_items.length + 1}');
    _items
      ..removeWhere((e) => e.id == saved.id)
      ..insert(0, saved);
    state = AsyncData(List.unmodifiable(_items));
    return saved;
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((e) => e.id == id);
    state = AsyncData(List.unmodifiable(_items));
  }

  @override
  Future<void> refresh() async => state = AsyncData(List.unmodifiable(_items));
}

/// Mocked catalog backend: "Hobbit" finds a book, [offlineQuery] behaves like
/// a dropped connection, and everything else returns no results.
MediaCatalogService fakeCatalogService() => MediaCatalogService(
  client: MockClient((request) async {
    final query = request.url.queryParameters['title'] ?? '';
    if (query.contains(offlineQuery)) {
      throw http.ClientException('Network is unreachable', request.url);
    }
    if (query.contains('Hobbit')) {
      return http.Response(
        jsonEncode({
          'docs': [
            {
              'title': 'The Hobbit',
              'author_name': ['J.R.R. Tolkien'],
              'subject': ['Fantasy'],
              'first_publish_year': 1937,
              'number_of_pages_median': 310,
            },
          ],
        }),
        200,
      );
    }
    return http.Response('{"docs":[]}', 200);
  }),
);

/// Pumps frames until [finder] matches, failing after [timeout].
///
/// Works both under fake time (`flutter test`) and real time (on a device),
/// unlike `pumpAndSettle`, which returns before debounce timers fire live.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  const step = Duration(milliseconds: 100);
  for (var waited = Duration.zero; waited < timeout; waited += step) {
    await tester.pump(step);
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out after $timeout waiting for $finder');
}

Future<void> _tapAndSettle(WidgetTester tester, Finder finder) async {
  // On a real device the soft keyboard shrinks the viewport and can cover the
  // target; close it and let the insets animate away before scrolling to it.
  if (FocusManager.instance.primaryFocus?.context != null) {
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Focuses [finder] like a user would, then types [text]. On a device the
/// text-input connection is set up asynchronously, so give it a moment.
Future<void> _enterText(WidgetTester tester, Finder finder, String text) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.enterText(finder, text);
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) =>
    _tapAndSettle(tester, find.text(label).last);

/// Init app -> navigate tabs -> search catalog (offline + success) ->
/// validate form -> save -> verify the entry is on the shelf.
Future<void> runMainUserJourney(WidgetTester tester) async {
  final catalog = fakeCatalogService();
  addTearDown(catalog.close);

  // 1. App initialisation (signed-in user, empty shelf).
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value(FakeUser())),
        mediaEntriesProvider.overrideWith(InMemoryMediaEntriesController.new),
        mediaCatalogProvider.overrideWithValue(catalog),
        socialRepositoryProvider.overrideWithValue(
          FakeSocialRepository(currentUid: FakeUser().uid),
        ),
      ],
      child: const MyShelfApp(),
    ),
  );
  await pumpUntilFound(tester, find.text('MyShelf'));
  await tester.pumpAndSettle();

  // 2. Navigate through every tab of the shell.
  await _openTab(tester, 'Books');
  expect(find.text('Your books shelf is empty'), findsOneWidget);
  await _openTab(tester, 'Movies');
  expect(find.text('Your movies shelf is empty'), findsOneWidget);
  await _openTab(tester, 'Series');
  expect(find.text('Your series shelf is empty'), findsOneWidget);
  await _openTab(tester, 'Profile');
  expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
  await _openTab(tester, 'Home');
  expect(find.text('MyShelf'), findsOneWidget);

  // 3. Search the online catalog.
  await _tapAndSettle(tester, find.byTooltip('Search your shelf').first);
  expect(find.widgetWithText(AppBar, 'Search'), findsOneWidget);
  await _tapAndSettle(tester, find.text('Online catalog'));
  final searchField = find.byType(TextField).first;

  // 3a. Offline: a friendly error with a retry button, not an endless spinner.
  await _enterText(tester, searchField, offlineQuery);
  await pumpUntilFound(tester, find.text('Try again'));
  expect(find.textContaining('internet connection'), findsOneWidget);
  expect(find.byType(LinearProgressIndicator), findsNothing);

  // 3b. Connection back: results appear.
  await _enterText(tester, searchField, 'The Hobbit');
  await pumpUntilFound(tester, find.byTooltip('Add to shelf'));
  expect(find.textContaining('J.R.R. Tolkien'), findsOneWidget);

  // 4. Add the result; the form opens pre-filled from the catalog.
  await _tapAndSettle(tester, find.byTooltip('Add to shelf').first);
  expect(find.text('Add book'), findsOneWidget);
  expect(find.widgetWithText(TextFormField, 'J.R.R. Tolkien'), findsOneWidget);

  // 5. Strict validation blocks an invalid value...
  final totalPages = find.widgetWithText(TextFormField, 'Total pages');
  await _enterText(tester, totalPages, '-50');
  await _tapAndSettle(tester, find.text('Save to shelf'));
  expect(find.text('Negative values are not allowed'), findsOneWidget);
  expect(find.text('Add book'), findsOneWidget, reason: 'form must stay open');

  // ...and saving succeeds once it is fixed.
  await _enterText(tester, totalPages, '310');
  await _tapAndSettle(tester, find.text('Save to shelf'));
  expect(find.text('Add book'), findsNothing);

  // 6. Back to the shell: the new book is on the Books shelf.
  await _tapAndSettle(tester, find.byType(BackButton));
  await _openTab(tester, 'Books');
  expect(find.text('The Hobbit'), findsOneWidget);
  expect(find.textContaining('J.R.R. Tolkien'), findsOneWidget);
}
