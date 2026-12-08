import 'dart:convert';
import 'dart:io';

import 'package:currensee/core/services/frankfurter_api_service.dart';
import 'package:currensee/core/services/local_storage_service.dart';
import 'package:currensee/core/utils/number_formatter.dart';
import 'package:currensee/data/datasources/frankfurter_remote_datasource.dart';
import 'package:currensee/data/datasources/local_cache_datasource.dart';
import 'package:currensee/data/models/currency_model.dart';
import 'package:currensee/data/models/exchange_rate_model.dart';
import 'package:currensee/data/models/historical_rate_point.dart';
import 'package:currensee/data/repositories/currency_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Frankfurter v2 models & service', () {
    test('parses currencies, rates, single pair, and historical series', () async {
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/v2/currencies')) {
          return http.Response(
            jsonEncode([
              {
                'iso_code': 'USD',
                'iso_numeric': '840',
                'name': 'United States Dollar',
                'symbol': r'$',
                'type': 'currency',
              },
              {
                'iso_code': 'IDR',
                'iso_numeric': '360',
                'name': 'Indonesian Rupiah',
                'symbol': 'Rp',
                'type': 'currency',
              },
            ]),
            200,
          );
        }
        if (path.endsWith('/v2/rate/USD/IDR')) {
          return http.Response(
            jsonEncode({
              'date': '2026-12-08',
              'base': 'USD',
              'quote': 'IDR',
              'rate': 18384,
            }),
            200,
          );
        }
        if (path.endsWith('/v2/rates') &&
            request.url.queryParameters.containsKey('quotes')) {
          return http.Response(
            jsonEncode([
              {
                'date': '2026-12-07',
                'base': 'USD',
                'quote': 'IDR',
                'rate': 18350,
              },
              {
                'date': '2026-12-08',
                'base': 'USD',
                'quote': 'IDR',
                'rate': 18384,
              },
            ]),
            200,
          );
        }
        if (path.endsWith('/v2/rates')) {
          return http.Response(
            jsonEncode([
              {
                'date': '2026-12-08',
                'base': 'USD',
                'quote': 'EUR',
                'rate': 0.9412,
              },
              {
                'date': '2026-12-08',
                'base': 'USD',
                'quote': 'IDR',
                'rate': 18384,
              },
            ]),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final api = FrankfurterApiService(client: client);

      final currencies = await api.getCurrencies();
      expect(currencies, hasLength(2));
      expect(currencies.first.code, 'USD');

      final pair = await api.getPairRate('USD', 'IDR');
      expect(pair.rate, 18384.0);
      expect(pair.date, '2026-12-08');

      final same = await api.getPairRate('USD', 'USD');
      expect(same.rate, 1.0);

      final rates = await api.getLatestRates('USD');
      expect(rates, hasLength(2));
      expect(rates.first.rate, 0.9412);

      final history = await api.getHistoricalRates(
        base: 'USD',
        quote: 'IDR',
        from: DateTime(2026, 12, 7),
        to: DateTime(2026, 12, 8),
      );
      expect(history, hasLength(2));
      expect(history.last.rate, 18384.0);
    });

    test('repository falls back to local cache when network fails', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.create();

      var shouldFail = false;
      final client = MockClient((request) async {
        if (shouldFail) {
          throw const SocketException('Offline');
        }
        return http.Response(
          jsonEncode({
            'date': '2026-12-08',
            'base': 'USD',
            'quote': 'IDR',
            'rate': 18384,
          }),
          200,
        );
      });

      final repo = CurrencyRepository(
        remote: FrankfurterRemoteDatasource(
          FrankfurterApiService(client: client),
        ),
        local: LocalCacheDatasource(storage),
      );

      final onlineResult = await repo.getPairRate('USD', 'IDR');
      expect(onlineResult.isFromCache, isFalse);
      expect(onlineResult.data.rate, 18384.0);

      shouldFail = true;
      final offlineResult = await repo.getPairRate('USD', 'IDR');
      expect(offlineResult.isFromCache, isTrue);
      expect(offlineResult.data.rate, 18384.0);
    });

    test('model serialization roundtrips cleanly', () {
      const currency = CurrencyModel(
        code: 'EUR',
        name: 'Euro',
        symbol: '€',
        type: 'currency',
      );
      expect(CurrencyModel.fromJson(currency.toJson()).name, 'Euro');

      const rate = ExchangeRateModel(
        date: '2026-12-08',
        base: 'USD',
        quote: 'JPY',
        rate: 151.25,
      );
      expect(ExchangeRateModel.fromJson(rate.toJson()).rate, 151.25);

      final point = HistoricalRatePoint.fromJson({
        'date': '2026-12-08',
        'rate': 151.25,
      });
      expect(point.rate, 151.25);
    });
  });

  group('NumberFormatter', () {
    test('formats amounts and rates according to preference', () {
      expect(
        NumberFormatter.formatAmount(
          18384,
          'IDR',
          preference: NumberFormatPreference.usCommaDot,
        ),
        '18,384',
      );
      expect(
        NumberFormatter.formatAmount(
          1234.56,
          'USD',
          preference: NumberFormatPreference.euDotComma,
        ),
        '1.234,56',
      );
      expect(
        NumberFormatter.formatAmount(
          1234.56,
          'USD',
          preference: NumberFormatPreference.spaceDot,
        ),
        '1 234.56',
      );
      expect(NumberFormatter.formatRate(0.000054), '0.0000540');
      expect(NumberFormatter.parseInput('1,234.50'), 1234.5);
      expect(NumberFormatter.parseInput('12,5'), 12.5);
    });
  });
}
