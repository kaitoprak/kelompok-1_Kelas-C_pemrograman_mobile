/// Application-wide constants, API endpoints, and storage keys.
class AppConstants {
  AppConstants._();

  static const String appName = 'CurrenSee';
  static const String appTagline = 'Reference Exchange Rates & Converter';
  static const String appVersion = '1.0.0';

  // Frankfurter v2 API
  static const String apiBaseUrl = 'https://api.frankfurter.dev/v2';
  static const String apiDocsUrl = 'https://frankfurter.dev/';
  static const String apiAttribution =
      'Reference exchange rates sourced from Frankfurter API (v2), '
      'which aggregates official central bank and institutional reference rates.';

  static const String referenceRateNotice =
      'Reference rates are published daily by central banks and institutions, '
      'not tick-by-tick live trading prices.';

  // Defaults
  static const String defaultSourceCurrency = 'USD';
  static const String defaultTargetCurrency = 'IDR';
  static const double defaultAmount = 1.0;

  // Popular currencies specified for CurrenSee
  static const List<String> popularCurrencies = [
    'USD',
    'EUR',
    'GBP',
    'JPY',
    'IDR',
    'SGD',
    'AUD',
    'CAD',
    'CHF',
    'CNY',
    'KRW',
    'MYR',
    'THB',
    'SAR',
  ];

  // Quick pairs displayed on Home
  static const List<List<String>> defaultQuickPairs = [
    ['USD', 'IDR'],
    ['EUR', 'IDR'],
    ['SGD', 'IDR'],
    ['USD', 'JPY'],
    ['GBP', 'USD'],
    ['AUD', 'IDR'],
  ];

  // Initial starter favorites on first launch
  static const List<List<String>> starterFavorites = [
    ['USD', 'IDR'],
    ['USD', 'JPY'],
    ['EUR', 'IDR'],
    ['SGD', 'IDR'],
  ];

  // SharedPreferences keys
  static const String keyCurrenciesCache = 'cache_currencies_v2';
  static const String keyRatesCachePrefix = 'cache_rates_v2_';
  static const String keyPairCachePrefix = 'cache_pair_v2_';
  static const String keyFavorites = 'user_favorites_v1';
  static const String keyFavoritesInitialized = 'user_favorites_initialized_v1';
  static const String keySettings = 'user_settings_v1';
}
