import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/historical_rate_point.dart';
import '../../../data/repositories/currency_repository.dart';

/// State manager for the Historical Exchange Rates chart screen.
class ChartsProvider extends ChangeNotifier {
  ChartsProvider(
    this._repository, {
    String? initialBase,
  }) {
    final src =
        (initialBase ?? AppConstants.defaultSourceCurrency).toUpperCase();
    _baseCurrency = src;
    _targetCurrency = src == AppConstants.defaultTargetCurrency
        ? AppConstants.defaultSourceCurrency
        : AppConstants.defaultTargetCurrency;
  }

  final CurrencyRepository _repository;

  late String _baseCurrency;
  late String _targetCurrency;
  ChartRange _range = ChartRange.thirtyDays;
  List<HistoricalRatePoint> _points = [];
  bool _isLoading = false;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  String get baseCurrency => _baseCurrency;
  String get targetCurrency => _targetCurrency;
  ChartRange get range => _range;
  List<HistoricalRatePoint> get points => _points;
  bool get isLoading => _isLoading;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;

  double? get latestRate => _points.isEmpty ? null : _points.last.rate;
  String? get latestDate => _points.isEmpty ? null : _points.last.date;

  /// Previous rate: start of the selected period (or prior point for 7D comparison).
  double? get previousRate {
    if (_points.isEmpty) return null;
    return _points.first.rate;
  }

  String? get previousDate => _points.isEmpty ? null : _points.first.date;

  double? get periodHigh {
    if (_points.isEmpty) return null;
    return _points.map((p) => p.rate).reduce((a, b) => a > b ? a : b);
  }

  double? get periodLow {
    if (_points.isEmpty) return null;
    return _points.map((p) => p.rate).reduce((a, b) => a < b ? a : b);
  }

  double? get percentChange {
    final start = previousRate;
    final end = latestRate;
    if (start == null || end == null || start == 0) return null;
    return ((end - start) / start) * 100;
  }

  Future<void> initialize() async {
    await fetchHistory();
  }

  Future<void> setBaseCurrency(String code) async {
    final upper = code.toUpperCase();
    if (upper == _baseCurrency) return;
    _baseCurrency = upper;
    await fetchHistory();
  }

  Future<void> setTargetCurrency(String code) async {
    final upper = code.toUpperCase();
    if (upper == _targetCurrency) return;
    _targetCurrency = upper;
    await fetchHistory();
  }

  Future<void> setPair(String base, String target) async {
    _baseCurrency = base.toUpperCase();
    _targetCurrency = target.toUpperCase();
    await fetchHistory();
  }

  Future<void> setRange(ChartRange newRange) async {
    if (_range == newRange) return;
    _range = newRange;
    await fetchHistory();
  }

  Future<void> swapCurrencies() async {
    final temp = _baseCurrency;
    _baseCurrency = _targetCurrency;
    _targetCurrency = temp;
    await fetchHistory();
  }

  Future<void> fetchHistory() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.getHistoricalRates(
        base: _baseCurrency,
        quote: _targetCurrency,
        range: _range,
      );
      _points = result.data;
      _isFromCache = result.isFromCache;
      _cachedAt = result.cachedAt;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
