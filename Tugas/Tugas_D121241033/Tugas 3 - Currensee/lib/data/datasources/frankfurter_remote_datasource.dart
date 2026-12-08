import '../../core/services/frankfurter_api_service.dart';
import '../models/currency_model.dart';
import '../models/exchange_rate_model.dart';
import '../models/historical_rate_point.dart';

/// Remote datasource backed by Frankfurter API v2.
class FrankfurterRemoteDatasource {
  FrankfurterRemoteDatasource(this._api);

  final FrankfurterApiService _api;

  Future<List<CurrencyModel>> fetchCurrencies() => _api.getCurrencies();

  Future<List<ExchangeRateModel>> fetchLatestRates(String base) =>
      _api.getLatestRates(base);

  Future<ExchangeRateModel> fetchPairRate(String base, String quote) =>
      _api.getPairRate(base, quote);

  Future<List<HistoricalRatePoint>> fetchHistoricalRates({
    required String base,
    required String quote,
    required DateTime from,
    required DateTime to,
  }) =>
      _api.getHistoricalRates(base: base, quote: quote, from: from, to: to);
}
