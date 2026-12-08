import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/currency_model.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../data/repositories/currency_repository.dart';

/// State manager for the Rates Explorer screen.
class RatesProvider extends ChangeNotifier {
  RatesProvider(
    this._repository, {
    String? initialBase,
  }) : _baseCurrency =
            (initialBase ?? AppConstants.defaultSourceCurrency).toUpperCase();

  final CurrencyRepository _repository;

  String _baseCurrency;
  String _searchQuery = '';
  bool _popularOnly = true;
  List<ExchangeRateModel> _rates = [];
  bool _isLoading = false;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  String get baseCurrency => _baseCurrency;
  String get searchQuery => _searchQuery;
  bool get popularOnly => _popularOnly;
  List<ExchangeRateModel> get rates => _rates;
  bool get isLoading => _isLoading;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;

  String? get latestDate {
    if (_rates.isEmpty) return null;
    final dates = _rates.map((r) => r.date).where((d) => d.isNotEmpty).toList()
      ..sort();
    return dates.isEmpty ? null : dates.last;
  }

  Future<void> initialize() async {
    await fetchRates();
  }

  Future<void> setBaseCurrency(String code) async {
    final upper = code.toUpperCase();
    if (upper == _baseCurrency) return;
    _baseCurrency = upper;
    await fetchRates();
  }

  void setSearchQuery(String query) {
    _searchQuery = query.trim();
    notifyListeners();
  }

  void setPopularOnly(bool value) {
    if (_popularOnly == value) return;
    _popularOnly = value;
    notifyListeners();
  }

  Future<void> fetchRates() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.getLatestRates(_baseCurrency);
      _rates = result.data;
      _isFromCache = result.isFromCache;
      _cachedAt = result.cachedAt;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Filters and sorts rates using [catalog] for currency name matching.
  List<ExchangeRateModel> filteredRates(List<CurrencyModel> catalog) {
    final nameMap = {for (final c in catalog) c.code: c.name};
    final popularSet = AppConstants.popularCurrencies.toSet();
    final q = _searchQuery.toLowerCase();

    final filtered = _rates.where((rate) {
      if (rate.quote == _baseCurrency) return false;
      // When searching, search across all currencies so users always find matches
      if (q.isEmpty && _popularOnly && !popularSet.contains(rate.quote)) {
        return false;
      }
      if (q.isEmpty) return true;
      final name = (nameMap[rate.quote] ?? '').toLowerCase();
      return rate.quote.toLowerCase().contains(q) || name.contains(q);
    }).toList();

    filtered.sort((a, b) {
      final aPop = popularSet.contains(a.quote);
      final bPop = popularSet.contains(b.quote);
      if (aPop != bPop) return aPop ? -1 : 1;
      if (aPop && bPop) {
        return AppConstants.popularCurrencies
            .indexOf(a.quote)
            .compareTo(AppConstants.popularCurrencies.indexOf(b.quote));
      }
      return a.quote.compareTo(b.quote);
    });

    return filtered;
  }
}
