import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:world_explorer/models/country_model.dart';
import 'package:world_explorer/services/country_local_cache.dart';
import 'package:world_explorer/services/country_service.dart';

void main() {
  group('CountryService.fetchCountries', () {
    test('joins country metadata with the latest indicator values', () async {
      final service = CountryService(
        client: MockClient((request) async {
          expect(request.url.queryParameters['mrv'], anyOf(isNull, '1'));
          if (request.url.path.endsWith('/country')) {
            return http.Response(
              jsonEncode([
                {'total': 2},
                [
                  {
                    'id': 'IDN',
                    'name': 'Indonesia',
                    'iso2Code': 'ID',
                    'region': {'value': 'East Asia & Pacific'},
                    'capitalCity': 'Jakarta',
                  },
                  {
                    'id': 'AAA',
                    'name': 'Regional aggregate',
                    'iso2Code': 'AA',
                    'region': {'value': 'Aggregates'},
                    'capitalCity': '',
                  },
                ],
              ]),
              200,
            );
          }

          expect(request.url.queryParameters['mrv'], '1');
          final isPopulation = request.url.path.contains('SP.POP.TOTL');
          return http.Response(
            jsonEncode([
              {'total': 2},
              [
                {
                  'countryiso3code': 'IDN',
                  'date': '2022',
                  'value': isPopulation ? 275000000 : 1904569,
                },
                {
                  'countryiso3code': 'IDN',
                  'date': '2023',
                  'value': isPopulation ? 277000000 : 1904569,
                },
              ],
            ]),
            200,
          );
        }),
      );

      final result = await service.fetchCountries();
      service.close();

      expect(result.fromCache, isFalse);
      expect(result.countries, hasLength(1));
      expect(result.countries.single.name, 'Indonesia');
      expect(result.countries.single.population, 277000000);
      expect(result.countries.single.populationYear, 2023);
      expect(result.countries.single.area, 1904569);
      expect(result.countries.single.areaYear, 2023);
    });

    test('reports HTTP errors instead of returning empty success data',
        () async {
      final service = CountryService(
        client: MockClient((request) async => http.Response('', 503)),
      );

      await expectLater(
        service.fetchCountries(allowCacheFallback: false),
        throwsA(isA<CountryServiceException>()),
      );
      service.close();
    });

    test('maps timeout failures to an Indonesian error message', () async {
      final service = CountryService(
        client: MockClient((request) async {
          throw TimeoutException('timed out');
        }),
      );

      await expectLater(
        service.fetchCountries(allowCacheFallback: false),
        throwsA(
          isA<CountryServiceException>().having(
            (error) => error.message,
            'message',
            contains('habis waktu'),
          ),
        ),
      );
      service.close();
    });

    test('falls back to cached countries when the network fails', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = CountryLocalCache(preferences: prefs);
      await cache.save(const [
        CountryModel(
          name: 'France',
          code: 'FR',
          region: 'Europe & Central Asia',
          flagUrl: 'https://flagcdn.com/w320/fr.png',
          capital: 'Paris',
          population: 68000000,
          populationYear: 2024,
        ),
      ]);

      final service = CountryService(
        client: MockClient((request) async => http.Response('', 503)),
        cache: cache,
      );

      final result = await service.fetchCountries();
      service.close();

      expect(result.fromCache, isTrue);
      expect(result.countries.single.name, 'France');
    });

    test('rejects malformed indicator payloads', () async {
      final service = CountryService(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/country')) {
            return http.Response(
              jsonEncode([
                {'total': 1},
                [
                  {
                    'id': 'IDN',
                    'name': 'Indonesia',
                    'iso2Code': 'ID',
                    'region': {'value': 'East Asia & Pacific'},
                    'capitalCity': 'Jakarta',
                  },
                ],
              ]),
              200,
            );
          }
          return http.Response(jsonEncode({'error': true}), 200);
        }),
      );

      await expectLater(
        service.fetchCountries(allowCacheFallback: false),
        throwsA(isA<CountryServiceException>()),
      );
      service.close();
    });
  });

  group('CountryLocalCache', () {
    test('saves and restores country lists', () async {
      SharedPreferences.setMockInitialValues({});
      final cache = CountryLocalCache(
        preferences: await SharedPreferences.getInstance(),
      );

      await cache.save(const [
        CountryModel(
          name: 'Japan',
          code: 'JP',
          region: 'East Asia & Pacific',
          flagUrl: 'https://flagcdn.com/w320/jp.png',
          capital: 'Tokyo',
        ),
      ]);

      final restored = await cache.load();
      expect(restored, isNotNull);
      expect(restored, hasLength(1));
      expect(restored!.single.code, 'JP');
    });
  });
}
