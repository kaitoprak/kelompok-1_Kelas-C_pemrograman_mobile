import '../../core/constants/app_constants.dart';
import '../../core/services/local_storage_service.dart';
import '../models/app_settings_model.dart';
import '../models/currency_model.dart';
import '../models/exchange_rate_model.dart';
import '../models/favorite_pair_model.dart';
import '../models/historical_rate_point.dart';

/// Local persistence & cache datasource using [LocalStorageService].
class LocalCacheDatasource {
  LocalCacheDatasource(this._storage);

  final LocalStorageService _storage;

  static const String _historyPrefix = 'cache_history_v2_';

  // --- Currencies cache ---

  Future<void> cacheCurrencies(List<CurrencyModel> currencies) async {
    await _storage.writeJson(AppConstants.keyCurrenciesCache, {
      'cachedAt': DateTime.now().toIso8601String(),
      'items': currencies.map((c) => c.toJson()).toList(),
    });
  }

  RateFetchResult<List<CurrencyModel>>? getCachedCurrencies() {
    final raw = _storage.readJson(AppConstants.keyCurrenciesCache);
    if (raw is! Map<String, dynamic>) return null;
    final items = raw['items'];
    if (items is! List) return null;
    final list = items
        .whereType<Map<String, dynamic>>()
        .map(CurrencyModel.fromJson)
        .toList();
    if (list.isEmpty) return null;
    return RateFetchResult(
      data: list,
      isFromCache: true,
      cachedAt: DateTime.tryParse((raw['cachedAt'] ?? '').toString()),
    );
  }

  // --- Latest rates cache ---

  Future<void> cacheLatestRates(
    String base,
    List<ExchangeRateModel> rates,
  ) async {
    final key = '${AppConstants.keyRatesCachePrefix}${base.toUpperCase()}';
    await _storage.writeJson(key, {
      'cachedAt': DateTime.now().toIso8601String(),
      'items': rates.map((r) => r.toJson()).toList(),
    });
  }

  RateFetchResult<List<ExchangeRateModel>>? getCachedLatestRates(String base) {
    final key = '${AppConstants.keyRatesCachePrefix}${base.toUpperCase()}';
    final raw = _storage.readJson(key);
    if (raw is! Map<String, dynamic>) return null;
    final items = raw['items'];
    if (items is! List) return null;
    final list = items
        .whereType<Map<String, dynamic>>()
        .map(ExchangeRateModel.fromJson)
        .toList();
    if (list.isEmpty) return null;
    return RateFetchResult(
      data: list,
      isFromCache: true,
      cachedAt: DateTime.tryParse((raw['cachedAt'] ?? '').toString()),
    );
  }

  // --- Pair rate cache ---

  Future<void> cachePairRate(ExchangeRateModel rate) async {
    final key =
        '${AppConstants.keyPairCachePrefix}${rate.base.toUpperCase()}_${rate.quote.toUpperCase()}';
    await _storage.writeJson(key, {
      'cachedAt': DateTime.now().toIso8601String(),
      'item': rate.toJson(),
    });
  }

  RateFetchResult<ExchangeRateModel>? getCachedPairRate(
    String base,
    String quote,
  ) {
    final b = base.toUpperCase();
    final q = quote.toUpperCase();
    final key = '${AppConstants.keyPairCachePrefix}${b}_$q';
    final raw = _storage.readJson(key);
    if (raw is Map<String, dynamic> && raw['item'] is Map<String, dynamic>) {
      return RateFetchResult(
        data: ExchangeRateModel.fromJson(raw['item'] as Map<String, dynamic>),
        isFromCache: true,
        cachedAt: DateTime.tryParse((raw['cachedAt'] ?? '').toString()),
      );
    }

    // Fallback: look inside cached latest rates for `base`
    final baseRates = getCachedLatestRates(b);
    if (baseRates != null) {
      for (final item in baseRates.data) {
        if (item.quote == q) {
          return RateFetchResult(
            data: item,
            isFromCache: true,
            cachedAt: baseRates.cachedAt,
          );
        }
      }
    }
    return null;
  }

  // --- Historical rates cache ---

  Future<void> cacheHistoricalRates(
    String base,
    String quote,
    ChartRange range,
    List<HistoricalRatePoint> points,
  ) async {
    final key =
        '$_historyPrefix${base.toUpperCase()}_${quote.toUpperCase()}_${range.name}';
    await _storage.writeJson(key, {
      'cachedAt': DateTime.now().toIso8601String(),
      'items': points
          .map((p) => {'date': p.date, 'rate': p.rate})
          .toList(),
    });
  }

  RateFetchResult<List<HistoricalRatePoint>>? getCachedHistoricalRates(
    String base,
    String quote,
    ChartRange range,
  ) {
    final key =
        '$_historyPrefix${base.toUpperCase()}_${quote.toUpperCase()}_${range.name}';
    final raw = _storage.readJson(key);
    if (raw is! Map<String, dynamic>) return null;
    final items = raw['items'];
    if (items is! List) return null;
    final list = items
        .whereType<Map<String, dynamic>>()
        .map(HistoricalRatePoint.fromJson)
        .toList();
    if (list.isEmpty) return null;
    return RateFetchResult(
      data: list,
      isFromCache: true,
      cachedAt: DateTime.tryParse((raw['cachedAt'] ?? '').toString()),
    );
  }

  // --- Favorites ---

  Future<List<FavoritePairModel>> loadFavorites() async {
    final initialized = _storage.getBool(AppConstants.keyFavoritesInitialized);
    final raw = _storage.readJson(AppConstants.keyFavorites);

    if (!initialized && raw == null) {
      final starters = AppConstants.starterFavorites
          .map(
            (pair) => FavoritePairModel(
              base: pair[0],
              quote: pair[1],
              createdAt: DateTime.now(),
            ),
          )
          .toList();
      await saveFavorites(starters);
      await _storage.setBool(AppConstants.keyFavoritesInitialized, true);
      return starters;
    }

    if (raw is! List) return [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(FavoritePairModel.fromJson)
        .toList();
  }

  Future<void> saveFavorites(List<FavoritePairModel> favorites) async {
    await _storage.setBool(AppConstants.keyFavoritesInitialized, true);
    await _storage.writeJson(
      AppConstants.keyFavorites,
      favorites.map((f) => f.toJson()).toList(),
    );
  }

  // --- Settings ---

  AppSettingsModel loadSettings() {
    final raw = _storage.readJson(AppConstants.keySettings);
    if (raw is! Map<String, dynamic>) {
      return const AppSettingsModel();
    }
    return AppSettingsModel.fromJson(raw);
  }

  Future<void> saveSettings(AppSettingsModel settings) async {
    await _storage.writeJson(AppConstants.keySettings, settings.toJson());
  }

  // --- Cache clearing ---

  Future<int> clearApiCache() async {
    final keys = _storage.getKeys().where((k) {
      return k == AppConstants.keyCurrenciesCache ||
          k.startsWith(AppConstants.keyRatesCachePrefix) ||
          k.startsWith(AppConstants.keyPairCachePrefix) ||
          k.startsWith(_historyPrefix);
    }).toList();

    for (final key in keys) {
      await _storage.remove(key);
    }
    return keys.length;
  }
}
