import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../data/repositories/currency_repository.dart';

/// State manager for the Home currency converter screen.
class ConverterProvider extends ChangeNotifier {
  ConverterProvider(
    this._repository, {
    String? initialSource,
  }) {
    final src = (initialSource ?? AppConstants.defaultSourceCurrency)
        .toUpperCase();
    _sourceCurrency = src;
    _targetCurrency = src == AppConstants.defaultTargetCurrency
        ? AppConstants.defaultSourceCurrency
        : AppConstants.defaultTargetCurrency;
  }

  final CurrencyRepository _repository;

  late String _sourceCurrency;
  late String _targetCurrency;
  String _amountRaw = '1';
  double? _amountValue = 1.0;
  String? _validationError;

  ExchangeRateModel? _currentRate;
  Map<String, ExchangeRateModel> _quickRates = {};
  bool _isLoading = false;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;
  int _swapCount = 0;

  String get sourceCurrency => _sourceCurrency;
  String get targetCurrency => _targetCurrency;
  String get amountRaw => _amountRaw;
  double? get amountValue => _amountValue;
  String? get validationError => _validationError;
  ExchangeRateModel? get currentRate => _currentRate;
  Map<String, ExchangeRateModel> get quickRates => _quickRates;
  bool get isLoading => _isLoading;
  bool get isFromCache => _isFromCache;
  DateTime? get cachedAt => _cachedAt;
  String? get errorMessage => _errorMessage;
  int get swapCount => _swapCount;

  double? get convertedAmount {
    if (_amountValue == null || _currentRate == null) return null;
    return _amountValue! * _currentRate!.rate;
  }

  Future<void> initialize() async {
    await refresh();
  }

  void updateAmount(String input) {
    _amountRaw = input;
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      _amountValue = null;
      _validationError = 'Enter an amount to convert';
      notifyListeners();
      return;
    }

    final parsed = NumberFormatter.parseInput(trimmed);
    if (parsed == null) {
      _amountValue = null;
      _validationError = 'Enter a valid numeric amount';
    } else if (parsed <= 0) {
      _amountValue = null;
      _validationError = 'Amount must be greater than zero';
    } else if (parsed > 1e15) {
      _amountValue = null;
      _validationError = 'Amount is too large';
    } else {
      _amountValue = parsed;
      _validationError = null;
    }
    notifyListeners();
  }

  Future<void> setSourceCurrency(String code) async {
    final upper = code.toUpperCase();
    if (upper == _sourceCurrency) return;
    _sourceCurrency = upper;
    await refresh();
  }

  Future<void> setTargetCurrency(String code) async {
    final upper = code.toUpperCase();
    if (upper == _targetCurrency) return;
    _targetCurrency = upper;
    await refresh();
  }

  Future<void> selectPair(String source, String target) async {
    _sourceCurrency = source.toUpperCase();
    _targetCurrency = target.toUpperCase();
    await refresh();
  }

  Future<void> swapCurrencies() async {
    final prevSource = _sourceCurrency;
    _sourceCurrency = _targetCurrency;
    _targetCurrency = prevSource;
    _swapCount++;
    notifyListeners();
    await refresh();
  }

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final pairResult = await _repository.getPairRate(
        _sourceCurrency,
        _targetCurrency,
      );
      _currentRate = pairResult.data;
      _isFromCache = pairResult.isFromCache;
      _cachedAt = pairResult.cachedAt;

      // Also refresh quick pairs anchored to source or default USD/IDR base
      await _loadQuickPairs();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadQuickPairs() async {
    try {
      // Fetch rates for USD & EUR/SGD or current source if needed for quick pairs
      final basesNeeded = <String>{};
      for (final pair in AppConstants.defaultQuickPairs) {
        basesNeeded.add(pair[0]);
      }

      final Map<String, ExchangeRateModel> collected = {};
      for (final base in basesNeeded) {
        final res = await _repository.getLatestRates(base);
        for (final item in res.data) {
          collected['${item.base}_${item.quote}'] = item;
        }
      }
      _quickRates = collected;
    } catch (_) {
      // Quick pairs are supplementary; keep any previously loaded rates.
    }
  }
}
