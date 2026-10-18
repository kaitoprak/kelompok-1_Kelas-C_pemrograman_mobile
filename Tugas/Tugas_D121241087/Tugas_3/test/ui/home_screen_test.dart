import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:world_explorer/services/country_local_cache.dart';
import 'package:world_explorer/services/country_service.dart';
import 'package:world_explorer/ui/screens/home_screen.dart';
import 'package:world_explorer/ui/widgets/country_detail_sheet.dart';
import 'package:world_explorer/ui/widgets/header_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'shows loading, then filters countries by name, capital, and code',
      (tester) async {
    final requestGate = Completer<void>();
    final service = CountryService(
      client: MockClient((request) async {
        await requestGate.future;
        return _successResponse(request);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(countryService: service)),
    );
    await tester.pump();
    expect(find.text('Menjelajahi dunia…'), findsOneWidget);

    requestGate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Temukan negara'), findsOneWidget);
    expect(find.textContaining('Dunia dalam'), findsOneWidget);
    expect(find.textContaining(r'\n'), findsNothing);

    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Japan');
    await tester.pump();
    expect(find.text('1 negara'), findsOneWidget);
    expect(find.text('Japan').last, findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Jakarta');
    await tester.pump();
    expect(find.text('1 negara'), findsOneWidget);
    expect(find.text('Indonesia'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'fr');
    await tester.pump();
    expect(find.text('1 negara'), findsOneWidget);
    expect(find.text('France'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Europe & Central Asia').last);
    await tester.pump();
    expect(find.text('1 negara'), findsOneWidget);
    expect(find.text('France'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    service.close();
  });

  testWidgets('shows an error and retry loads data successfully',
      (tester) async {
    var requestCount = 0;
    final service = CountryService(
      client: MockClient((request) async {
        requestCount++;
        if (requestCount <= 3) {
          return http.Response('', 503);
        }
        return _successResponse(request);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(countryService: service)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Data belum bisa dimuat'), findsOneWidget);

    await tester.tap(find.text('Coba Lagi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Temukan negara'), findsOneWidget);
    expect(requestCount, 6);

    await tester.pumpWidget(const SizedBox.shrink());
    service.close();
  });

  testWidgets('opens country details when a card is tapped', (tester) async {
    final service = CountryService(
      client: MockClient((request) async => _successResponse(request)),
    );

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(countryService: service)),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Temukan negara'), findsOneWidget);

    final indonesia = find.text('Indonesia', skipOffstage: false);
    expect(indonesia, findsWidgets);
    await tester.scrollUntilVisible(
      indonesia.first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.text('Indonesia').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CountryDetailSheet), findsOneWidget);
    expect(find.text('Ibu kota'), findsOneWidget);
    expect(find.text('Jakarta'), findsWidgets);

    await tester.tap(find.byTooltip('Tutup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CountryDetailSheet), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    service.close();
  });

  testWidgets('shows offline banner when cache fallback is used',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final cache = CountryLocalCache(preferences: prefs);
    final warmService = CountryService(
      client: MockClient((request) async => _successResponse(request)),
      cache: cache,
    );
    await warmService.fetchCountries();
    warmService.close();

    final offlineService = CountryService(
      client: MockClient((request) async => http.Response('', 503)),
      cache: cache,
    );

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(countryService: offlineService)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.textContaining('Menampilkan data tersimpan'),
      findsOneWidget,
    );
    expect(find.text('Temukan negara'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    offlineService.close();
  });

  testWidgets('shows empty results messaging for unmatched search',
      (tester) async {
    final service = CountryService(
      client: MockClient((request) async => _successResponse(request)),
    );

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(countryService: service)),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Atlantis');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Negara tidak ditemukan'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    service.close();
  });

  testWidgets('header renders a real line break instead of escaped slash-n',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HeaderWidget(countryCount: 3),
        ),
      ),
    );

    expect(find.text('Dunia dalam\ngenggamanmu.'), findsOneWidget);
    expect(find.text(r'Dunia dalam\ngenggamanmu.'), findsNothing);
  });
}

http.Response _successResponse(http.Request request) {
  final path = request.url.path;
  if (path.endsWith('/country')) {
    return http.Response(
      jsonEncode([
        {'total': 3},
        [
          {
            'id': 'IDN',
            'name': 'Indonesia',
            'iso2Code': 'ID',
            'region': {'value': 'East Asia & Pacific'},
            'capitalCity': 'Jakarta',
          },
          {
            'id': 'JPN',
            'name': 'Japan',
            'iso2Code': 'JP',
            'region': {'value': 'East Asia & Pacific'},
            'capitalCity': 'Tokyo',
          },
          {
            'id': 'FRA',
            'name': 'France',
            'iso2Code': 'FR',
            'region': {'value': 'Europe & Central Asia'},
            'capitalCity': 'Paris',
          },
        ],
      ]),
      200,
    );
  }

  final isPopulation = path.contains('SP.POP.TOTL');
  final values = {
    'IDN': isPopulation ? 278000000 : 1904569,
    'JPN': isPopulation ? 123000000 : 377975,
    'FRA': isPopulation ? 68000000 : 551695,
  };
  return http.Response(
    jsonEncode([
      {'total': values.length},
      values.entries
          .map(
            (entry) => {
              'countryiso3code': entry.key,
              'date': '2024',
              'value': entry.value,
            },
          )
          .toList(),
    ]),
    200,
  );
}
