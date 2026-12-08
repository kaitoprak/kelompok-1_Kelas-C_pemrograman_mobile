/// Represents a single exchange rate record from Frankfurter API v2.
class ExchangeRateModel {
  const ExchangeRateModel({
    required this.date,
    required this.base,
    required this.quote,
    required this.rate,
  });

  final String date;
  final String base;
  final String quote;
  final double rate;

  factory ExchangeRateModel.fromJson(Map<String, dynamic> json) {
    return ExchangeRateModel(
      date: (json['date'] ?? '').toString(),
      base: (json['base'] ?? '').toString().toUpperCase(),
      quote: (json['quote'] ?? '').toString().toUpperCase(),
      rate: (json['rate'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'base': base,
        'quote': quote,
        'rate': rate,
      };
}

/// Wrapper for a rate response with cache/offline status metadata.
class RateFetchResult<T> {
  const RateFetchResult({
    required this.data,
    required this.isFromCache,
    this.cachedAt,
  });

  final T data;
  final bool isFromCache;
  final DateTime? cachedAt;
}
