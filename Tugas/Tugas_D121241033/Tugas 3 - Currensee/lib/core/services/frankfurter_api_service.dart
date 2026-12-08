import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../data/models/currency_model.dart';
import '../../data/models/exchange_rate_model.dart';
import '../../data/models/historical_rate_point.dart';
import '../constants/app_constants.dart';
import '../utils/date_formatter.dart';

/// Custom exception for Frankfurter API & network errors.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.isNetworkError = false});

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  @override
  String toString() => message;
}

/// HTTP client wrapper for Frankfurter API v2 (`https://api.frankfurter.dev/v2`).
class FrankfurterApiService {
  FrankfurterApiService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 12);

  void close() => _client.close();

  /// Fetches all supported currencies from `/v2/currencies`.
  Future<List<CurrencyModel>> getCurrencies() async {
    final uri = Uri.parse('${AppConstants.apiBaseUrl}/currencies');
    final decoded = await _getJson(uri);
    if (decoded is! List) {
      throw const ApiException('Unexpected currencies response format.');
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(CurrencyModel.fromJson)
        .where((c) => c.code.isNotEmpty)
        .toList();
  }

  /// Fetches latest available rates for [base] from `/v2/rates?base=...`.
  Future<List<ExchangeRateModel>> getLatestRates(String base) async {
    final normalizedBase = base.toUpperCase();
    final uri = Uri.parse(
      '${AppConstants.apiBaseUrl}/rates',
    ).replace(queryParameters: {'base': normalizedBase});

    final decoded = await _getJson(uri);
    if (decoded is! List) {
      throw const ApiException('Unexpected rates response format.');
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ExchangeRateModel.fromJson)
        .where((r) => r.quote.isNotEmpty)
        .toList();
  }

  /// Fetches the latest rate for [base] -> [quote] from `/v2/rate/{base}/{quote}`.
  Future<ExchangeRateModel> getPairRate(String base, String quote) async {
    final normalizedBase = base.toUpperCase();
    final normalizedQuote = quote.toUpperCase();

    if (normalizedBase == normalizedQuote) {
      return ExchangeRateModel(
        date: DateFormatter.toApiDate(DateTime.now()),
        base: normalizedBase,
        quote: normalizedQuote,
        rate: 1.0,
      );
    }

    final uri = Uri.parse(
      '${AppConstants.apiBaseUrl}/rate/$normalizedBase/$normalizedQuote',
    );
    final decoded = await _getJson(uri);
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('Unexpected conversion rate response format.');
    }
    return ExchangeRateModel.fromJson(decoded);
  }

  /// Fetches historical rates for [base] -> [quote] between [from] and [to].
  Future<List<HistoricalRatePoint>> getHistoricalRates({
    required String base,
    required String quote,
    required DateTime from,
    required DateTime to,
  }) async {
    final normalizedBase = base.toUpperCase();
    final normalizedQuote = quote.toUpperCase();

    if (normalizedBase == normalizedQuote) {
      return [
        HistoricalRatePoint(
          date: DateFormatter.toApiDate(from),
          parsedDate: from,
          rate: 1.0,
        ),
        HistoricalRatePoint(
          date: DateFormatter.toApiDate(to),
          parsedDate: to,
          rate: 1.0,
        ),
      ];
    }

    final uri = Uri.parse('${AppConstants.apiBaseUrl}/rates').replace(
      queryParameters: {
        'base': normalizedBase,
        'quotes': normalizedQuote,
        'from': DateFormatter.toApiDate(from),
        'to': DateFormatter.toApiDate(to),
      },
    );

    final decoded = await _getJson(uri);
    if (decoded is! List) {
      throw const ApiException('Unexpected historical rates response format.');
    }

    final points = decoded
        .whereType<Map<String, dynamic>>()
        .map(HistoricalRatePoint.fromJson)
        .toList()
      ..sort((a, b) => a.parsedDate.compareTo(b.parsedDate));

    return points;
  }

  Future<dynamic> _getJson(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return jsonDecode(response.body);
      }

      String message =
          'Server returned status ${response.statusCode}. Please try again.';
      try {
        final errBody = jsonDecode(response.body);
        if (errBody is Map<String, dynamic>) {
          final apiMsg = errBody['message'] ?? errBody['error'];
          if (apiMsg != null && apiMsg.toString().isNotEmpty) {
            message = apiMsg.toString();
          }
        }
      } catch (_) {
        // Keep default status message when error body is not JSON.
      }

      throw ApiException(message, statusCode: response.statusCode);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Request timed out. Check your internet connection and retry.',
        isNetworkError: true,
      );
    } on SocketException {
      throw const ApiException(
        'No internet connection. Please check your network and retry.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw const ApiException(
        'Unable to reach Frankfurter API. Please try again later.',
        isNetworkError: true,
      );
    } on FormatException {
      throw const ApiException('Received invalid data format from the API.');
    }
  }
}
