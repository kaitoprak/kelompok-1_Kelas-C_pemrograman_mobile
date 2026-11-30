import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_shelf/core/widgets/shelf_widgets.dart';
import 'package:my_shelf/data/media_catalog_service.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/features/search_screen.dart';
import 'package:my_shelf/providers/app_providers.dart';

class _FakeMediaEntriesController extends MediaEntriesController {
  _FakeMediaEntriesController(this.entries);
  final List<MediaEntry> entries;

  @override
  Future<List<MediaEntry>> build() async => entries;
}

void main() {
  final sampleEntries = [
    MediaEntry(
      id: 'book-1',
      type: MediaType.book,
      title: 'Foundation',
      creator: 'Isaac Asimov',
      genre: 'Sci-Fi',
      status: MediaStatus.completed,
      totalPages: 250,
      pagesRead: 250,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ),
    MediaEntry(
      id: 'movie-1',
      type: MediaType.movie,
      title: 'Interstellar',
      creator: 'Christopher Nolan',
      genre: 'Sci-Fi',
      status: MediaStatus.completed,
      durationMinutes: 169,
      createdAt: DateTime(2026, 1, 2),
      updatedAt: DateTime(2026, 1, 2),
    ),
  ];

  Widget buildSearchScreen({
    List<MediaEntry>? entries,
    MediaCatalogService? catalogService,
  }) {
    return ProviderScope(
      overrides: [
        mediaEntriesProvider.overrideWith(
          () => _FakeMediaEntriesController(entries ?? sampleEntries),
        ),
        if (catalogService != null)
          mediaCatalogProvider.overrideWithValue(catalogService),
      ],
      child: const MaterialApp(home: SearchScreen()),
    );
  }

  group('SearchScreen', () {
    testWidgets('searches shelf entries and filters by type', (tester) async {
      await tester.pumpWidget(buildSearchScreen());
      await tester.pumpAndSettle();

      expect(find.widgetWithText(EntryTile, 'Foundation'), findsOneWidget);
      expect(find.widgetWithText(EntryTile, 'Interstellar'), findsOneWidget);

      // Search for 'Interstellar'
      await tester.enterText(find.byType(TextField).first, 'Interstellar');
      await tester.pumpAndSettle();

      expect(find.widgetWithText(EntryTile, 'Foundation'), findsNothing);
      expect(find.widgetWithText(EntryTile, 'Interstellar'), findsOneWidget);

      // Clear search
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(EntryTile, 'Foundation'), findsOneWidget);
      expect(find.widgetWithText(EntryTile, 'Interstellar'), findsOneWidget);
    });

    testWidgets(
      'shows empty state when no shelf items match and allows catalog switch',
      (tester) async {
        await tester.pumpWidget(buildSearchScreen());
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'NonExistentBook');
        await tester.pumpAndSettle();

        expect(find.text('Nothing found on your shelf'), findsOneWidget);
        expect(find.text('Search online catalog'), findsOneWidget);

        // Tap search online catalog
        await tester.tap(find.text('Search online catalog'));
        await tester.pumpAndSettle();

        // Should switch to online catalog mode
        expect(find.text('Online catalog'), findsWidgets);
      },
    );

    testWidgets('shows user-friendly error and retry when catalog is offline', (
      tester,
    ) async {
      final offlineCatalogService = MediaCatalogService(
        client: MockClient((_) async {
          throw http.ClientException('Network unreachable');
        }),
      );
      addTearDown(offlineCatalogService.close);

      await tester.pumpWidget(
        buildSearchScreen(catalogService: offlineCatalogService),
      );
      await tester.pumpAndSettle();

      // Switch to Online catalog segment
      await tester.tap(find.text('Online catalog'));
      await tester.pumpAndSettle();

      // Type search query
      await tester.enterText(find.byType(TextField).first, 'Dune');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      // Verify user-friendly error state with retry button
      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets(
      'shows a searching state, not "No results", until the search finishes',
      (tester) async {
        final slowCatalogService = MediaCatalogService(
          client: MockClient((_) async {
            await Future<void>.delayed(const Duration(seconds: 2));
            return http.Response('{"docs":[]}', 200);
          }),
        );
        addTearDown(slowCatalogService.close);

        await tester.pumpWidget(
          buildSearchScreen(catalogService: slowCatalogService),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Online catalog'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'Zzyzx');
        await tester.pump(const Duration(milliseconds: 100)); // debouncing
        expect(find.text('Searching the catalog…'), findsOneWidget);
        expect(find.text('No results found'), findsNothing);

        await tester.pump(const Duration(milliseconds: 500)); // in flight
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.text('No results found'), findsNothing);

        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('No results found'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
      },
    );

    testWidgets('ignores a stale response after the search is cleared', (
      tester,
    ) async {
      final slowCatalogService = MediaCatalogService(
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(seconds: 1));
          return http.Response(
            jsonEncode({
              'docs': [
                {'title': 'Dune'},
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(slowCatalogService.close);

      await tester.pumpWidget(
        buildSearchScreen(catalogService: slowCatalogService),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Online catalog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Dune');
      await tester.pump(const Duration(milliseconds: 600)); // request sent
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump(const Duration(seconds: 2)); // stale response lands
      await tester.pumpAndSettle();

      expect(find.byTooltip('Add to shelf'), findsNothing);
      expect(find.text('Search the catalog'), findsOneWidget);

      // Typing a new query must not flash the stale "Dune" result while the
      // new search is still debouncing.
      await tester.enterText(find.byType(TextField).first, 'Emma');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byTooltip('Add to shelf'), findsNothing);
      expect(find.text('Searching the catalog…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    });

    testWidgets('shows catalog search results successfully', (tester) async {
      final onlineCatalogService = MediaCatalogService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'docs': [
                {
                  'title': 'Dune',
                  'author_name': ['Frank Herbert'],
                  'subject': ['Science Fiction'],
                  'first_publish_year': 1965,
                  'number_of_pages_median': 896,
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(onlineCatalogService.close);

      await tester.pumpWidget(
        buildSearchScreen(catalogService: onlineCatalogService),
      );
      await tester.pumpAndSettle();

      // Switch to Online catalog
      await tester.tap(find.text('Online catalog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Dune');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(Card, 'Dune'), findsOneWidget);
      expect(find.textContaining('Frank Herbert'), findsOneWidget);
      expect(find.byTooltip('Add to shelf'), findsOneWidget);
    });

    testWidgets(
      'loads full movie details before opening form from Online catalog',
      (tester) async {
        final movieCatalogService = MediaCatalogService(
          tmdbApiKey: 'test-key',
          client: MockClient((request) async {
            if (request.url.path == '/3/search/movie') {
              return http.Response(
                jsonEncode({
                  'results': [
                    {
                      'id': 693134,
                      'title': 'Dune: Part Two',
                      'release_date': '2024-02-27',
                      'overview': 'Paul unites with the Fremen.',
                      'genre_ids': [878],
                      'poster_path': '/poster.jpg',
                    },
                  ],
                }),
                200,
              );
            }
            if (request.url.path == '/3/movie/693134') {
              return http.Response(
                jsonEncode({
                  'release_date': '2024-02-27',
                  'runtime': 166,
                  'overview': 'Paul unites with the Fremen.',
                  'genres': [
                    {'name': 'Science Fiction'},
                  ],
                  'poster_path': '/poster.jpg',
                  'credits': {
                    'crew': [
                      {'job': 'Director', 'name': 'Denis Villeneuve'},
                    ],
                  },
                }),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );
        addTearDown(movieCatalogService.close);

        MediaEntry? pushedEntry;
        final router = GoRouter(
          initialLocation: '/search',
          routes: [
            GoRoute(
              path: '/search',
              builder: (_, _) =>
                  const SearchScreen(initialScope: SearchScope.catalog),
            ),
            GoRoute(
              path: '/entry/new/:type',
              builder: (_, state) {
                pushedEntry = state.extra as MediaEntry?;
                return const Scaffold(body: Text('Edit Form Opened'));
              },
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mediaEntriesProvider.overrideWith(
                () => _FakeMediaEntriesController(sampleEntries),
              ),
              mediaCatalogProvider.overrideWithValue(movieCatalogService),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Movie'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'Dune');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Add to shelf'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Form Opened'), findsOneWidget);
        expect(pushedEntry, isNotNull);
        expect(pushedEntry!.creator, 'Denis Villeneuve');
        expect(pushedEntry!.durationMinutes, 166);
      },
    );

    testWidgets('applies inProgress preset filter from Home links', (
      tester,
    ) async {
      final entries = [
        ...sampleEntries,
        MediaEntry(
          id: 'book-active',
          type: MediaType.book,
          title: 'Dune Messiah',
          creator: 'Frank Herbert',
          status: MediaStatus.currentlyReading,
          createdAt: DateTime(2026, 1, 3),
          updatedAt: DateTime(2026, 1, 3),
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mediaEntriesProvider.overrideWith(
              () => _FakeMediaEntriesController(entries),
            ),
          ],
          child: const MaterialApp(
            home: SearchScreen(
              initialPreset: ShelfPresetFilter.inProgress,
              autofocus: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(EntryTile, 'Dune Messiah'), findsOneWidget);
      expect(find.widgetWithText(EntryTile, 'Foundation'), findsNothing);
      expect(find.widgetWithText(EntryTile, 'Interstellar'), findsNothing);
      expect(find.text('In progress'), findsOneWidget);
    });

    testWidgets('marks Online catalog items that are already on the shelf', (
      tester,
    ) async {
      final onlineCatalogService = MediaCatalogService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'docs': [
                {'title': 'Foundation', 'author_name': ['Isaac Asimov']},
                {'title': 'Dune', 'author_name': ['Frank Herbert']},
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(onlineCatalogService.close);

      await tester.pumpWidget(
        buildSearchScreen(catalogService: onlineCatalogService),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Online catalog'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Fo');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Already on your shelf'), findsOneWidget);
      expect(find.byTooltip('Add to shelf'), findsOneWidget);
    });
  });
}
