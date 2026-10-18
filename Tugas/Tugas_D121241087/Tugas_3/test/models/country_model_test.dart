import 'package:flutter_test/flutter_test.dart';
import 'package:world_explorer/models/country_model.dart';

void main() {
  group('CountryModel.fromJson', () {
    test('parses World Bank fields and derives a flag image URL', () {
      final country = CountryModel.fromJson({
        'name': 'Indonesia',
        'iso2Code': 'ID',
        'region': {'value': 'East Asia & Pacific'},
        'capitalCity': 'Jakarta',
      });

      expect(country.name, 'Indonesia');
      expect(country.code, 'ID');
      expect(country.region, 'East Asia & Pacific');
      expect(country.capital, 'Jakarta');
      expect(country.flagUrl, 'https://flagcdn.com/w320/id.png');
      expect(country.population, isNull);
    });

    test('accepts missing capital as an unavailable optional value', () {
      final country = CountryModel.fromJson({
        'name': 'Nauru',
        'iso2Code': 'NR',
        'region': {'value': 'East Asia & Pacific'},
      });

      expect(country.capital, isNull);
    });

    test('rejects records without required country identity', () {
      expect(
        () => CountryModel.fromJson({'name': 'Unknown'}),
        throwsFormatException,
      );
    });
  });

  group('CountryModel storage, equality, and copyWith', () {
    test('round-trips through storage JSON', () {
      const original = CountryModel(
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

      final restored = CountryModel.fromStorageJson(original.toJson());
      expect(restored, original);
    });

    test('copyWith updates selected fields and preserves the rest', () {
      const original = CountryModel(
        name: 'Japan',
        code: 'JP',
        region: 'East Asia & Pacific',
        flagUrl: 'https://flagcdn.com/w320/jp.png',
        capital: 'Tokyo',
      );

      final updated = original.copyWith(
        population: 123000000,
        populationYear: 2024,
      );

      expect(updated.name, 'Japan');
      expect(updated.capital, 'Tokyo');
      expect(updated.population, 123000000);
      expect(updated.populationYear, 2024);
      expect(updated, isNot(original));
    });
  });
}
