import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/country_model.dart';
import 'country_local_cache.dart';

class CountryServiceException implements Exception {
  const CountryServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CountryFetchResult {
  const CountryFetchResult({
    required this.countries,
    this.fromCache = false,
  });

  final List<CountryModel> countries;
  final bool fromCache;
}

class CountryService {
  CountryService({
    http.Client? client,
    CountryLocalCache? cache,
  })  : _client = client ?? http.Client(),
        _cache = cache;

  static const _countryUrl = 'https://api.worldbank.org/v2/country';
  static const _populationUrl =
      'https://api.worldbank.org/v2/country/all/indicator/SP.POP.TOTL';
  static const _areaUrl =
      'https://api.worldbank.org/v2/country/all/indicator/AG.SRF.TOTL.K2';
  static const _requestTimeout = Duration(seconds: 25);

  final http.Client _client;
  final CountryLocalCache? _cache;

  Future<CountryFetchResult> fetchCountries({
    bool allowCacheFallback = true,
  }) async {
    try {
      final countries = await _fetchFromNetwork();
      await _cache?.save(countries);
      return CountryFetchResult(countries: countries);
    } on CountryServiceException {
      if (!allowCacheFallback) {
        rethrow;
      }
      final cached = await _cache?.load();
      if (cached != null && cached.isNotEmpty) {
        return CountryFetchResult(countries: cached, fromCache: true);
      }
      rethrow;
    }
  }

  Future<List<CountryModel>> _fetchFromNetwork() async {
    try {
      final responses = await Future.wait<Object?>([
        _getJson(
          Uri.parse('$_countryUrl?format=json&per_page=400'),
        ),
        _getJson(
          Uri.parse('$_populationUrl?format=json&mrv=1&per_page=500'),
        ),
        _getJson(
          Uri.parse('$_areaUrl?format=json&mrv=1&per_page=500'),
        ),
      ]);

      final metadata = _arrayPayload(responses[0], 'daftar negara');
      final populationByCode =
          _latestIndicatorValues(responses[1], 'data populasi');
      final areaByCode =
          _latestIndicatorValues(responses[2], 'data luas wilayah');

      final countries = <CountryModel>[];
      for (final item in metadata) {
        if (item is! Map<String, dynamic>) {
          continue;
        }

        final regionValue = item['region'];
        final region =
            regionValue is Map<String, dynamic> ? regionValue['value'] : null;
        if (region == 'Aggregates') {
          continue;
        }

        try {
          final country = CountryModel.fromJson(item);
          final alpha3Code = item['id'];
          if (alpha3Code is! String || alpha3Code.isEmpty) {
            continue;
          }
          final population = populationByCode[alpha3Code];
          final area = areaByCode[alpha3Code];
          countries.add(
            country.copyWith(
              population: population?.value.round(),
              populationYear: population?.year,
              area: area?.value,
              areaYear: area?.year,
            ),
          );
        } on FormatException {
          continue;
        }
      }

      if (countries.isEmpty) {
        throw const CountryServiceException(
          'API tidak mengembalikan data negara yang dapat ditampilkan.',
        );
      }

      countries.sort((a, b) => a.name.compareTo(b.name));
      return countries;
    } on CountryServiceException {
      rethrow;
    } on TimeoutException {
      throw const CountryServiceException(
        'Koneksi ke layanan data negara habis waktu. Periksa internet Anda lalu coba lagi.',
      );
    } on http.ClientException catch (error) {
      throw CountryServiceException(
        'Tidak dapat terhubung ke layanan data negara: ${error.message}',
      );
    } on FormatException catch (error) {
      throw CountryServiceException(
        'Format data dari layanan negara tidak valid: ${error.message}',
      );
    } catch (error) {
      if (_isSocketException(error)) {
        throw const CountryServiceException(
          'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
        );
      }
      throw CountryServiceException('Gagal memuat data negara: $error');
    }
  }

  void close() {
    _client.close();
  }

  Future<Object?> _getJson(Uri uri) async {
    final response = await _client.get(uri).timeout(_requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CountryServiceException(
        'Layanan data negara merespons dengan kode ${response.statusCode}.',
      );
    }

    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const CountryServiceException(
        'Layanan data negara mengirim respons yang tidak dapat dibaca.',
      );
    }
  }

  List<Object?> _arrayPayload(Object? response, String label) {
    if (response is List && response.length > 1 && response[1] is List) {
      return List<Object?>.from(response[1] as List);
    }
    throw CountryServiceException('Respons $label dari API tidak valid.');
  }

  Map<String, _IndicatorValue> _latestIndicatorValues(
    Object? response,
    String label,
  ) {
    final entries = _arrayPayload(response, label);
    final values = <String, _IndicatorValue>{};

    for (final entry in entries) {
      if (entry is! Map<String, dynamic>) {
        continue;
      }

      final code = entry['countryiso3code'];
      final year = int.tryParse('${entry['date'] ?? ''}');
      final rawValue = entry['value'];
      final value = rawValue is num ? rawValue.toDouble() : null;
      if (code is! String || code.isEmpty || year == null || value == null) {
        continue;
      }

      final current = values[code];
      if (current == null || year > current.year) {
        values[code] = _IndicatorValue(value, year);
      }
    }

    return values;
  }

  bool _isSocketException(Object error) {
    return error.runtimeType.toString() == 'SocketException';
  }
}

class _IndicatorValue {
  const _IndicatorValue(this.value, this.year);

  final double value;
  final int year;
}
