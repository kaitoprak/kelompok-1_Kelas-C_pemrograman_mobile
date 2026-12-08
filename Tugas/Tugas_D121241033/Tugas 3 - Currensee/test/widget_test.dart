import 'dart:convert';

import 'package:currensee/app.dart';
import 'package:currensee/core/services/frankfurter_api_service.dart';
import 'package:currensee/core/services/local_storage_service.dart';
import 'package:currensee/data/datasources/frankfurter_remote_datasource.dart';
import 'package:currensee/data/datasources/local_cache_datasource.dart';
import 'package:currensee/data/repositories/currency_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  CurrencyRepository createMockRepo() {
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
            {
              'iso_code': 'EUR',
              'iso_numeric': '978',
              'name': 'Euro',
              'symbol': '€',
              'type': 'currency',
            },
            {
              'iso_code': 'JPY',
              'iso_numeric': '392',
              'name': 'Japanese Yen',
              'symbol': '¥',
              'type': 'currency',
            },
            {
              'iso_code': 'SGD',
              'iso_numeric': '702',
              'name': 'Singapore Dollar',
              'symbol': r'$',
              'type': 'currency',
            },
          ]),
          200,
        );
      }

      if (path.contains('/v2/rate/')) {
        final segments = path.split('/');
        final base = segments[segments.length - 2];
        final quote = segments.last;
        final rate = base == 'USD' && quote == 'IDR'
            ? 18384.0
            : base == 'IDR' && quote == 'USD'
                ? 0.0000544
                : 150.0;
        return http.Response(
          jsonEncode({
            'date': '2026-12-08',
            'base': base,
            'quote': quote,
            'rate': rate,
          }),
          200,
        );
      }

      if (path.endsWith('/v2/rates') &&
          request.url.queryParameters.containsKey('quotes')) {
        return http.Response(
          jsonEncode([
            {
              'date': '2026-12-01',
              'base': 'USD',
              'quote': 'IDR',
              'rate': 18200,
            },
            {
              'date': '2026-12-04',
              'base': 'USD',
              'quote': 'IDR',
              'rate': 18310,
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
        final base = request.url.queryParameters['base'] ?? 'USD';
        return http.Response(
          jsonEncode([
            {'date': '2026-12-08', 'base': base, 'quote': 'IDR', 'rate': 18384},
            {'date': '2026-12-08', 'base': base, 'quote': 'EUR', 'rate': 0.94},
            {'date': '2026-12-08', 'base': base, 'quote': 'JPY', 'rate': 151.2},
            {'date': '2026-12-08', 'base': base, 'quote': 'SGD', 'rate': 1.34},
          ]),
          200,
        );
      }

      return http.Response('Not found', 404);
    });

    return CurrencyRepository(
      remote: FrankfurterRemoteDatasource(FrankfurterApiService(client: client)),
      local: LocalCacheDatasource(
        LocalStorageService(_prefsInstance!),
      ),
    );
  }

  testWidgets('CurrenSee renders all 5 tabs and converts amounts live', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    _prefsInstance = await SharedPreferences.getInstance();

    final repo = createMockRepo();
    await tester.pumpWidget(CurrenSeeApp(repository: repo));
    await tester.pumpAndSettle();

    // Home converter displays branding, rate, and converted 1 USD -> 18,384 IDR
    expect(find.text('CurrenSee'), findsOneWidget);
    expect(find.text('18,384'), findsOneWidget);
    expect(find.textContaining('1 USD = 18,384.00 IDR'), findsOneWidget);

    // Entering 10 updates converted output immediately
    await tester.enterText(find.byType(TextField).first, '10');
    await tester.pump();
    expect(find.text('183,840'), findsOneWidget);

    // Entering 0 triggers input validation
    await tester.enterText(find.byType(TextField).first, '0');
    await tester.pump();
    expect(find.text('Amount must be greater than zero'), findsOneWidget);

    // Navigate to Rates tab
    await tester.tap(find.text('Rates'));
    await tester.pumpAndSettle();
    expect(find.text('Exchange Rates'), findsOneWidget);

    // Navigate to Charts tab
    await tester.tap(find.text('Charts'));
    await tester.pumpAndSettle();
    expect(find.text('Historical Charts'), findsOneWidget);
    expect(find.textContaining('+1.01%'), findsOneWidget);

    // Navigate to Favorites tab
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Favorite Pairs'), findsOneWidget);
    expect(find.text('USD / IDR'), findsOneWidget);

    // Navigate to Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Frankfurter API (v2)'), findsOneWidget);
  });
}

SharedPreferences? _prefsInstance;
