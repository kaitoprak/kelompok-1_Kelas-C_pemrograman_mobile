import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/app_settings_model.dart';
import '../../../data/models/currency_model.dart';
import '../../../data/repositories/currency_repository.dart';

/// Holds global user preferences and the shared currency catalog.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._repository) {
    _settings = _repository.loadSettings();
  }

  final CurrencyRepository _repository;

  late AppSettingsModel _settings;
  List<CurrencyModel> _currencies = [];
  bool _isLoadingCurrencies = false;
  String? _currenciesError;
  bool _currenciesFromCache = false;

  AppSettingsModel get settings => _settings;
  ThemeMode get themeMode => _settings.themeMode;
  String get defaultBaseCurrency => _settings.defaultBaseCurrency;
  NumberFormatPreference get numberFormat => _settings.numberFormat;

  List<CurrencyModel> get currencies => _currencies;
  bool get isLoadingCurrencies => _isLoadingCurrencies;
  String? get currenciesError => _currenciesError;
  bool get currenciesFromCache => _currenciesFromCache;

  /// Returns fiat currencies first (popular first), then others.
  List<CurrencyModel> get sortedCurrencies {
    final popularSet = AppConstants.popularCurrencies.toSet();
    final copy = List<CurrencyModel>.from(_currencies);
    copy.sort((a, b) {
      final aPop = popularSet.contains(a.code);
      final bPop = popularSet.contains(b.code);
      if (aPop != bPop) return aPop ? -1 : 1;
      if (aPop && bPop) {
        return AppConstants.popularCurrencies
            .indexOf(a.code)
            .compareTo(AppConstants.popularCurrencies.indexOf(b.code));
      }
      if (a.isFiat != b.isFiat) return a.isFiat ? -1 : 1;
      return a.code.compareTo(b.code);
    });
    return copy;
  }

  /// Looks up metadata for [code] from the fetched Frankfurter catalog.
  CurrencyModel currencyByCode(String code) {
    final upper = code.toUpperCase();
    for (final c in _currencies) {
      if (c.code == upper) return c;
    }
    return CurrencyModel(
      code: upper,
      name: upper,
      symbol: upper,
      type: 'currency',
    );
  }

  Future<void> loadCurrencies({bool forceRefresh = false}) async {
    _isLoadingCurrencies = true;
    _currenciesError = null;
    notifyListeners();

    try {
      final result = await _repository.getCurrencies(
        forceRefresh: forceRefresh,
      );
      _currencies = result.data;
      _currenciesFromCache = result.isFromCache;
    } catch (e) {
      _currenciesError = e.toString();
    } finally {
      _isLoadingCurrencies = false;
      notifyListeners();
    }
  }

  Future<void> updateDefaultBaseCurrency(String code) async {
    _settings = _settings.copyWith(defaultBaseCurrency: code.toUpperCase());
    notifyListeners();
    await _repository.saveSettings(_settings);
  }

  Future<void> updateThemeMode(ThemeMode mode) async {
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    await _repository.saveSettings(_settings);
  }

  Future<void> updateNumberFormat(NumberFormatPreference pref) async {
    _settings = _settings.copyWith(numberFormat: pref);
    notifyListeners();
    await _repository.saveSettings(_settings);
  }

  Future<int> clearCachedData() async {
    final removed = await _repository.clearCache();
    return removed;
  }
}
