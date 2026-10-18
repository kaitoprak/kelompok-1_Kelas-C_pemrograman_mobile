import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:world_explorer/models/country_model.dart';
import 'package:world_explorer/ui/widgets/country_card.dart';
import 'package:world_explorer/ui/widgets/country_detail_sheet.dart';
import 'package:world_explorer/ui/widgets/statistics_widget.dart';

void main() {
  const indonesia = CountryModel(
    name: 'Indonesia',
    code: 'ID',
    region: 'East Asia & Pacific',
    flagUrl: 'https://flagcdn.com/w320/id.png',
    capital: 'Jakarta',
    population: 278000000,
    populationYear: 2024,
    area: 1904569,
    areaYear: 2024,
  );

  const sparse = CountryModel(
    name: 'Nauru',
    code: 'NR',
    region: 'East Asia & Pacific',
    flagUrl: 'https://flagcdn.com/w320/nr.png',
  );

  testWidgets('CountryCard shows fallback labels for missing metrics',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 180,
            height: 220,
            child: CountryCard(country: sparse, onTap: () {}),
          ),
        ),
      ),
    );

    expect(find.text('Nauru'), findsOneWidget);
    expect(find.text('Ibu kota tidak tersedia'), findsOneWidget);
    expect(find.text('Populasi tidak tersedia'), findsOneWidget);
  });

  testWidgets('CountryDetailSheet lists available country facts',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CountryDetailSheet(country: indonesia),
        ),
      ),
    );

    expect(find.text('Indonesia'), findsOneWidget);
    expect(find.text('Jakarta'), findsOneWidget);
    expect(find.textContaining('jiwa'), findsOneWidget);
    expect(find.textContaining('km²'), findsOneWidget);
  });

  testWidgets('StatisticsWidget explains missing population coverage',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StatisticsWidget(
            countries: [indonesia, sparse],
          ),
        ),
      ),
    );

    expect(find.text('Sekilas dunia'), findsOneWidget);
    expect(
      find.textContaining('belum memiliki data populasi'),
      findsOneWidget,
    );
  });
}
