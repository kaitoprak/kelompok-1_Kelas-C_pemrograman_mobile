import 'package:intl/intl.dart';
import '../constants/currency_metadata.dart';

/// User-selectable number formatting style.
enum NumberFormatPreference {
  usCommaDot('1,234.56', 'Comma & Dot (1,234.56)', 'en_US'),
  euDotComma('1.234,56', 'Dot & Comma (1.234,56)', 'de_DE'),
  spaceDot('1 234.56', 'Space & Dot (1 234.56)', 'fr_CA');

  const NumberFormatPreference(this.example, this.label, this.locale);

  final String example;
  final String label;
  final String locale;

  static NumberFormatPreference fromName(String? name) {
    return NumberFormatPreference.values.firstWhere(
      (e) => e.name == name,
      orElse: () => NumberFormatPreference.usCommaDot,
    );
  }
}

/// Currency and exchange rate formatting utilities.
class NumberFormatter {
  NumberFormatter._();

  /// Formats a converted monetary amount using currency-appropriate precision.
  static String formatAmount(
    double value,
    String currencyCode, {
    NumberFormatPreference preference = NumberFormatPreference.usCommaDot,
    int? overrideDecimals,
  }) {
    final decimals =
        overrideDecimals ?? CurrencyMetadata.amountDecimals(currencyCode, value);
    return _formatWithStyle(value, decimals, preference);
  }

  /// Formats a unit exchange rate (e.g. 1 USD = 18,384.00 IDR or 0.7854 GBP).
  static String formatRate(
    double rate, {
    NumberFormatPreference preference = NumberFormatPreference.usCommaDot,
  }) {
    final decimals = CurrencyMetadata.rateDecimals(rate);
    return _formatWithStyle(rate, decimals, preference);
  }

  /// Formats a percentage change with leading + or - sign.
  static String formatPercentChange(double percent) {
    final prefix = percent > 0 ? '+' : '';
    return '$prefix${percent.toStringAsFixed(2)}%';
  }

  /// Parses user numeric input, accepting both '.' and ',' decimal styles.
  static double? parseInput(String raw) {
    final trimmed = raw.trim().replaceAll(' ', '');
    if (trimmed.isEmpty) return null;

    // Handle inputs containing both commas and dots vs single separator
    final hasComma = trimmed.contains(',');
    final hasDot = trimmed.contains('.');

    String normalized = trimmed;
    if (hasComma && hasDot) {
      // Whichever appears last is treated as the decimal separator.
      if (trimmed.lastIndexOf(',') > trimmed.lastIndexOf('.')) {
        normalized = trimmed.replaceAll('.', '').replaceAll(',', '.');
      } else {
        normalized = trimmed.replaceAll(',', '');
      }
    } else if (hasComma) {
      // If multiple commas or 3 digits after single comma when large, decide cleanly:
      final parts = trimmed.split(',');
      if (parts.length > 2) {
        normalized = trimmed.replaceAll(',', '');
      } else if (parts.length == 2 && parts[1].length == 3 && parts[0].isNotEmpty) {
        // Treat ambiguous '1,000' as 1000 only if user likely typed thousands;
        // otherwise allow decimal comma when <=2 or !=3 digits.
        normalized = trimmed.replaceAll(',', '');
      } else {
        normalized = trimmed.replaceAll(',', '.');
      }
    }

    return double.tryParse(normalized);
  }

  static String _formatWithStyle(
    double value,
    int decimals,
    NumberFormatPreference preference,
  ) {
    final pattern = decimals > 0 ? '#,##0.${'0' * decimals}' : '#,##0';
    final formatter = NumberFormat(pattern, 'en_US');
    final usFormatted = formatter.format(value);

    switch (preference) {
      case NumberFormatPreference.usCommaDot:
        return usFormatted;
      case NumberFormatPreference.euDotComma:
        return usFormatted
            .replaceAll(',', '_TMP_')
            .replaceAll('.', ',')
            .replaceAll('_TMP_', '.');
      case NumberFormatPreference.spaceDot:
        return usFormatted.replaceAll(',', ' ');
    }
  }
}
