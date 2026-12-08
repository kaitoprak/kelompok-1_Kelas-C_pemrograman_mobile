import '../../core/constants/currency_metadata.dart';

/// Represents a currency returned by Frankfurter `/v2/currencies`.
class CurrencyModel {
  const CurrencyModel({
    required this.code,
    required this.name,
    required this.symbol,
    required this.type,
    this.isoNumeric,
    this.startDate,
    this.endDate,
  });

  final String code;
  final String name;
  final String symbol;
  final String type;
  final String? isoNumeric;
  final String? startDate;
  final String? endDate;

  String get flag => CurrencyMetadata.flagFor(code, type: type);

  bool get isFiat => type == 'currency';

  factory CurrencyModel.fromJson(Map<String, dynamic> json) {
    return CurrencyModel(
      code: (json['iso_code'] ?? '').toString().toUpperCase(),
      name: (json['name'] ?? '').toString(),
      symbol: (json['symbol'] ?? '').toString(),
      type: (json['type'] ?? 'currency').toString(),
      isoNumeric: json['iso_numeric']?.toString(),
      startDate: json['start_date']?.toString(),
      endDate: json['end_date']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'iso_code': code,
        'name': name,
        'symbol': symbol,
        'type': type,
        'iso_numeric': isoNumeric,
        'start_date': startDate,
        'end_date': endDate,
      };
}
