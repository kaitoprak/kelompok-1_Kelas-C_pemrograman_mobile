import '../datasources/frankfurter_remote_datasource.dart';
import '../datasources/local_cache_datasource.dart';
import '../models/app_settings_model.dart';
import '../models/currency_model.dart';
import '../models/exchange_rate_model.dart';
import '../models/favorite_pair_model.dart';
import '../models/historical_rate_point.dart';

/// Coordinates remote Frankfurter API calls with local caching & persistence.
class CurrencyRepository {
  CurrencyRepository({
    required this._remote,
    required this._local,
  });

  final FrankfurterRemoteDatasource _remote;
  final LocalCacheDatasource _local;

  /// Retrieves supported currencies, falling back to cache when offline.
  Future<RateFetchResult<List<CurrencyModel>>> getCurrencies({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = _local.getCachedCurrencies();
      if (cached != null) {
        return cached;
      }
    }

    try {
      final currencies = await _remote.fetchCurrencies();
      await _local.cacheCurrencies(currencies);
      return RateFetchResult(data: currencies, isFromCache: false);
    } catch (error) {
      final fallback = _local.getCachedCurrencies();
      if (fallback != null) {
        return fallback;
      }
      rethrow;
    }
  }

  /// Fetches latest rates for [base], falling back to local cache on error.
  Future<RateFetchResult<List<ExchangeRateModel>>> getLatestRates(
    String base,
  ) async {
    try {
      final rates = await _remote.fetchLatestRates(base);
      await _local.cacheLatestRates(base, rates);
      return RateFetchResult(data: rates, isFromCache: false);
    } catch (error) {
      final fallback = _local.getCachedLatestRates(base);
      if (fallback != null) {
        return fallback;
      }
      rethrow;
    }
  }

  /// Fetches latest rate for a single [base]/[quote] pair, with cache fallback.
  Future<RateFetchResult<ExchangeRateModel>> getPairRate(
    String base,
    String quote,
  ) async {
    try {
      final rate = await _remote.fetchPairRate(base, quote);
      if (base.toUpperCase() != quote.toUpperCase()) {
        await _local.cachePairRate(rate);
      }
      return RateFetchResult(data: rate, isFromCache: false);
    } catch (error) {
      final fallback = _local.getCachedPairRate(base, quote);
      if (fallback != null) {
        return fallback;
      }
      rethrow;
    }
  }

  /// Fetches historical rates for [base]/[quote] over [range], with cache fallback.
  Future<RateFetchResult<List<HistoricalRatePoint>>> getHistoricalRates({
    required String base,
    required String quote,
    required ChartRange range,
  }) async {
    final now = DateTime.now();
    final to = DateTime(now.year, now.month, now.day);
    final from = to.subtract(Duration(days: range.days));

    try {
      final points = await _remote.fetchHistoricalRates(
        base: base,
        quote: quote,
        from: from,
        to: to,
      );
      if (base.toUpperCase() != quote.toUpperCase() && points.isNotEmpty) {
        await _local.cacheHistoricalRates(base, quote, range, points);
      }
      return RateFetchResult(data: points, isFromCache: false);
    } catch (error) {
      final fallback = _local.getCachedHistoricalRates(base, quote, range);
      if (fallback != null) {
        return fallback;
      }
      rethrow;
    }
  }

  Future<List<FavoritePairModel>> loadFavorites() => _local.loadFavorites();

  Future<void> saveFavorites(List<FavoritePairModel> favorites) =>
      _local.saveFavorites(favorites);

  AppSettingsModel loadSettings() => _local.loadSettings();

  Future<void> saveSettings(AppSettingsModel settings) =>
      _local.saveSettings(settings);

  Future<int> clearCache() => _local.clearApiCache();
}
