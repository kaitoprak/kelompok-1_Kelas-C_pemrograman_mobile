import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_shelf/data/media_catalog_service.dart';
import 'package:my_shelf/domain/media_entry.dart';

void main() {
  group('MediaCatalogService', () {
    test('maps book search results into entry metadata', () async {
      final service = MediaCatalogService(
        client: MockClient((request) async {
          expect(request.url.host, 'openlibrary.org');
          expect(request.url.queryParameters['title'], 'Dune');
          return http.Response(
            jsonEncode({
              'docs': [
                {
                  'title': 'Dune',
                  'author_name': ['Frank Herbert'],
                  'subject': ['Fiction', 'Science Fiction'],
                  'first_publish_year': 1965,
                  'number_of_pages_median': 896,
                  'first_sentence': ['A desert planet.'],
                  'cover_i': 123,
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final results = await service.search(MediaType.book, 'Dune');

      expect(results, hasLength(1));
      expect(results.single.title, 'Dune');
      expect(results.single.creator, 'Frank Herbert');
      expect(results.single.genre, 'Fiction, Science Fiction');
      expect(results.single.releaseYear, 1965);
      expect(results.single.totalPages, 896);
      expect(
        results.single.imageUrl,
        'https://covers.openlibrary.org/b/id/123-M.jpg',
      );
    });

    test('looks up books by ISBN and validates ISBN checksums', () async {
      final service = MediaCatalogService(
        client: MockClient((request) async {
          expect(request.url.host, 'openlibrary.org');
          expect(request.url.queryParameters['isbn'], '9780306406157');
          return http.Response(
            jsonEncode({
              'docs': [
                {
                  'title': 'The Structure of Scientific Revolutions',
                  'author_name': ['Thomas S. Kuhn'],
                  'subject': ['Science'],
                  'first_publish_year': 1962,
                  'number_of_pages_median': 264,
                  'cover_i': 123,
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final result = await service.searchBookByIsbn('978-0-306-40615-7');

      expect(result.title, 'The Structure of Scientific Revolutions');
      expect(result.creator, 'Thomas S. Kuhn');
      expect(result.totalPages, 264);
      expect(MediaCatalogService.normalizeIsbn('0306406152'), '0306406152');
      expect(MediaCatalogService.normalizeIsbn('9780306406158'), isNull);
    });

    test('maps movie search results', () async {
      final service = MediaCatalogService(
        client: MockClient((request) async {
          expect(request.url.host, 'en.wikipedia.org');
          expect(request.url.queryParameters['gsrsearch'], 'Arrival film');
          expect(request.url.queryParameters['origin'], '*');
          return http.Response(
            jsonEncode({
              'query': {
                'pages': {
                  '42': {
                    'pageid': 42,
                    'title': 'Arrival (film)',
                    'extract': 'Arrival is a 2016 science fiction film directed by Denis Villeneuve.',
                    'thumbnail': {'source': 'http://movies.example/poster'},
                  },
                  '43': {
                    'pageid': 43,
                    'title': 'Arrival',
                    'extract': 'Arrival(s) may refer to:',
                  },
                },
              },
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final result = (await service.search(MediaType.movie, 'Arrival')).single;

      expect(result.title, 'Arrival');
      expect(result.creator, 'Denis Villeneuve');
      expect(result.releaseYear, 2016);
      expect(result.imageUrl, 'https://movies.example/poster');
      expect(result.synopsis, contains('science fiction film'));
    });

    test('searches TMDB for movies and maps poster metadata', () async {
      final service = MediaCatalogService(
        tmdbApiKey: 'test-key',
        client: MockClient((request) async {
          expect(request.url.host, 'api.themoviedb.org');
          expect(request.url.path, '/3/search/movie');
          expect(request.url.queryParameters['api_key'], 'test-key');
          expect(request.url.queryParameters['query'], 'Dune: Part Two');
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': 693134,
                  'title': 'Dune: Part Two',
                  'release_date': '2024-02-27',
                  'overview': 'Paul Atreides unites with the Fremen.',
                  'genre_ids': [878, 12],
                  'poster_path': '/poster.jpg',
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final result = (await service.search(
        MediaType.movie,
        'Dune: Part Two',
      )).single;

      expect(result.externalId, 693134);
      expect(result.title, 'Dune: Part Two');
      expect(result.genre, 'Science Fiction, Adventure');
      expect(result.releaseYear, 2024);
      expect(result.imageUrl, 'https://image.tmdb.org/t/p/w500/poster.jpg');
      expect(result.synopsis, contains('Fremen'));
    });

    test(
      'loads movie director and runtime when a result is selected',
      () async {
        final service = MediaCatalogService(
          tmdbApiKey: 'test-key',
          client: MockClient((request) async {
            expect(request.url.path, '/3/movie/693134');
            expect(
              request.url.queryParameters['append_to_response'],
              'credits',
            );
            return http.Response(
              jsonEncode({
                'release_date': '2024-02-27',
                'runtime': 166,
                'overview': 'The story continues.',
                'genres': [
                  {'name': 'Adventure'},
                ],
                'poster_path': '/poster-details.jpg',
                'credits': {
                  'crew': [
                    {'job': 'Director', 'name': 'Denis Villeneuve'},
                    {'job': 'Writer', 'name': 'Frank Herbert'},
                  ],
                },
              }),
              200,
            );
          }),
        );
        addTearDown(service.close);
        const searchResult = MediaSearchResult(
          externalId: 693134,
          title: 'Dune: Part Two',
        );

        final result = await service.loadMovieDetails(searchResult);

        expect(result.creator, 'Denis Villeneuve');
        expect(result.genre, 'Adventure');
        expect(result.durationMinutes, 166);
        expect(result.releaseYear, 2024);
        expect(
          result.imageUrl,
          'https://image.tmdb.org/t/p/w500/poster-details.jpg',
        );
        expect(result.synopsis, 'The story continues.');
      },
    );

    test('falls back to Wikipedia when TMDB has no matching results', () async {
      final service = MediaCatalogService(
        tmdbApiKey: 'test-key',
        client: MockClient((request) async {
          if (request.url.host == 'api.themoviedb.org') {
            return http.Response('{"results":[]}', 200);
          }
          expect(request.url.host, 'en.wikipedia.org');
          return http.Response(
            jsonEncode({
              'query': {
                'pages': {
                  '42': {
                    'pageid': 42,
                    'title': 'Arrival (film)',
                    'extract': 'Arrival is a 2016 science fiction film.',
                  },
                },
              },
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final result = (await service.search(MediaType.movie, 'Arrival')).single;

      expect(result.title, 'Arrival');
      expect(result.releaseYear, 2016);
    });

    test('reports an invalid TMDB key instead of hiding the error', () async {
      final service = MediaCatalogService(
        tmdbApiKey: 'invalid-key',
        client: MockClient((_) async => http.Response('Unauthorized', 401)),
      );
      addTearDown(service.close);

      await expectLater(
        service.search(MediaType.movie, 'Dune'),
        throwsA(
          isA<MediaCatalogException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
    });

    test('loads series season and episode counts from TVmaze', () async {
      final service = MediaCatalogService(
        client: MockClient((request) async {
          if (request.url.path == '/search/shows') {
            return http.Response(
              jsonEncode([
                {
                  'show': {
                    'id': 42,
                    'name': 'Example Show',
                    'genres': ['Drama'],
                    'premiered': '2020-01-01',
                    'runtime': 45,
                    'summary': '<p>Stories &amp; people.</p>',
                    'image': {'medium': 'https://shows.example/poster'},
                  },
                },
              ]),
              200,
            );
          }
          expect(request.url.path, '/shows/42/episodes');
          return http.Response(
            jsonEncode([
              {'season': 1},
              {'season': 1},
              {'season': 2},
              {'season': 2},
              {'season': 0},
            ]),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final searchResult = (await service.search(
        MediaType.series,
        'Example Show',
      )).single;
      final result = await service.loadSeriesDetails(searchResult);

      expect(searchResult.title, 'Example Show');
      expect(searchResult.synopsis, 'Stories & people.');
      expect(result.totalSeasons, 2);
      expect(result.totalEpisodes, 4);
    });

    test('reports catalog HTTP errors', () async {
      final service = MediaCatalogService(
        client: MockClient((_) async => http.Response('Unavailable', 503)),
      );
      addTearDown(service.close);

      await expectLater(
        service.search(MediaType.book, 'Dune'),
        throwsA(isA<MediaCatalogException>()),
      );
    });

    test('handles network disconnection gracefully', () async {
      final service = MediaCatalogService(
        client: MockClient(
          (_) async => throw http.ClientException('Connection failed'),
        ),
      );
      addTearDown(service.close);

      await expectLater(
        service.search(MediaType.book, 'Dune'),
        throwsA(
          isA<MediaCatalogException>().having(
            (e) => e.message,
            'message',
            contains('internet connection'),
          ),
        ),
      );
    });

    test(
      'gives up with a friendly message when the catalog times out',
      () async {
        final service = MediaCatalogService(
          requestTimeout: const Duration(milliseconds: 50),
          client: MockClient((_) async {
            await Future<void>.delayed(const Duration(seconds: 5));
            return http.Response('[]', 200);
          }),
        );
        addTearDown(service.close);

        await expectLater(
          service.search(MediaType.series, 'Breaking Bad'),
          throwsA(
            isA<MediaCatalogException>().having(
              (e) => e.message,
              'message',
              contains('timed out'),
            ),
          ),
        );
      },
    );

    test('reports malformed catalog payloads as catalog errors', () async {
      final service = MediaCatalogService(
        client: MockClient(
          (_) async => http.Response('{"docs":[{"author_name":["X"]}]}', 200),
        ),
      );
      addTearDown(service.close);

      await expectLater(
        service.search(MediaType.book, 'Dune'),
        throwsA(
          isA<MediaCatalogException>().having(
            (e) => e.message,
            'message',
            contains('could not read'),
          ),
        ),
      );
    });

    test('skips individual malformed items when valid results exist', () async {
      final service = MediaCatalogService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'docs': [
                {'author_name': ['Missing Title']},
                {
                  'title': 'Dune',
                  'author_name': ['Frank Herbert'],
                },
              ],
            }),
            200,
          ),
        ),
      );
      addTearDown(service.close);

      final results = await service.search(MediaType.book, 'Dune');
      expect(results, hasLength(1));
      expect(results.single.title, 'Dune');
    });

    test('reports non-JSON catalog responses as catalog errors', () async {
      final service = MediaCatalogService(
        client: MockClient(
          (_) async => http.Response('<html>oops</html>', 200),
        ),
      );
      addTearDown(service.close);

      await expectLater(
        service.search(MediaType.series, 'Dark'),
        throwsA(isA<MediaCatalogException>()),
      );
    });
  });
}
