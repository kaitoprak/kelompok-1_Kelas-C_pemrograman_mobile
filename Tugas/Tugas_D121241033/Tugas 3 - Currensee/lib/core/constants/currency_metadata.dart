/// Metadata helpers for currency flags, indicators, and decimal conventions.
class CurrencyMetadata {
  CurrencyMetadata._();

  static const Map<String, String> _flagOverrides = {
    'USD': '🇺🇸',
    'EUR': '🇪🇺',
    'GBP': '🇬🇧',
    'JPY': '🇯🇵',
    'IDR': '🇮🇩',
    'SGD': '🇸🇬',
    'AUD': '🇦🇺',
    'CAD': '🇨🇦',
    'CHF': '🇨🇭',
    'CNY': '🇨🇳',
    'CNH': '🇨🇳',
    'KRW': '🇰🇷',
    'MYR': '🇲🇾',
    'THB': '🇹🇭',
    'SAR': '🇸🇦',
    'AED': '🇦🇪',
    'INR': '🇮🇳',
    'PHP': '🇵🇭',
    'VND': '🇻🇳',
    'HKD': '🇭🇰',
    'TWD': '🇹🇼',
    'NZD': '🇳🇿',
    'SEK': '🇸🇪',
    'NOK': '🇳🇴',
    'DKK': '🇩🇰',
    'PLN': '🇵🇱',
    'CZK': '🇨🇿',
    'HUF': '🇭🇺',
    'RON': '🇷🇴',
    'TRY': '🇹🇷',
    'ZAR': '🇿🇦',
    'BRL': '🇧🇷',
    'MXN': '🇲🇽',
    'ARS': '🇦🇷',
    'CLP': '🇨🇱',
    'COP': '🇨🇴',
    'PEN': '🇵🇪',
    'EGP': '🇪🇬',
    'NGN': '🇳🇬',
    'KES': '🇰🇪',
    'MAD': '🇲🇦',
    'QAR': '🇶🇦',
    'KWD': '🇰🇼',
    'BHD': '🇧🇭',
    'OMR': '🇴🇲',
    'JOD': '🇯🇴',
    'ILS': '🇮🇱',
    'PKR': '🇵🇰',
    'BDT': '🇧🇩',
    'LKR': '🇱🇰',
    'NPR': '🇳🇵',
    'MMK': '🇲🇲',
    'KHR': '🇰🇭',
    'LAK': '🇱🇦',
    'BND': '🇧🇳',
    'RUB': '🇷🇺',
    'UAH': '🇺🇦',
    'ISK': '🇮🇸',
    'ANG': '🇨🇼',
    'XCG': '🇨🇼',
    'XAF': '🌍',
    'XOF': '🌍',
    'XCD': '🏝️',
    'XPF': '🇵🇫',
    'XDR': '🌐',
    'XAU': '🥇',
    'XAG': '🥈',
    'XPT': '🪙',
    'XPD': '🪙',
  };

  /// Currencies typically displayed without decimal places for converted amounts.
  static const Set<String> zeroDecimalCurrencies = {
    'JPY',
    'KRW',
    'VND',
    'HUF',
    'CLP',
    'ISK',
    'PYG',
    'UGX',
    'RWF',
    'BIF',
    'DJF',
    'GNF',
    'KMF',
    'MGA',
    'VUV',
    'XAF',
    'XOF',
    'XPF',
  };

  /// Currencies with high nominal values where 0–2 decimals are standard.
  static const Set<String> largeUnitCurrencies = {
    'IDR',
    'COP',
    'IRR',
    'LBP',
    'SLL',
    'UZS',
    'KHR',
    'LAK',
  };

  /// Returns a flag emoji or recognizable visual indicator for [code] and [type].
  static String flagFor(String code, {String type = 'currency'}) {
    final upper = code.toUpperCase();
    if (_flagOverrides.containsKey(upper)) {
      return _flagOverrides[upper]!;
    }
    if (type == 'crypto') {
      return '₿';
    }
    if (type == 'metal') {
      return '🪙';
    }
    if (upper.length == 3 &&
        RegExp(r'^[A-Z]{3}$').hasMatch(upper) &&
        !upper.startsWith('X')) {
      return _countryCodeToFlag(upper.substring(0, 2));
    }
    return '💱';
  }

  static String _countryCodeToFlag(String countryCode) {
    final first = countryCode.codeUnitAt(0) - 0x41 + 0x1F1E6;
    final second = countryCode.codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCode(first) + String.fromCharCode(second);
  }

  /// Suggested fraction digits when displaying a converted amount.
  static int amountDecimals(String code, double value) {
    final upper = code.toUpperCase();
    final absVal = value.abs();
    if (absVal > 0 && absVal < 0.01) return 6;
    if (absVal > 0 && absVal < 1) return 4;
    if (zeroDecimalCurrencies.contains(upper)) return 0;
    if (largeUnitCurrencies.contains(upper) && absVal >= 100) return 0;
    return 2;
  }

  /// Suggested fraction digits when displaying a unit exchange rate.
  static int rateDecimals(double rate) {
    final absRate = rate.abs();
    if (absRate == 0) return 2;
    if (absRate < 0.001) return 7;
    if (absRate < 0.01) return 6;
    if (absRate < 0.1) return 5;
    if (absRate < 10) return 4;
    if (absRate < 1000) return 2;
    return 2;
  }
}
