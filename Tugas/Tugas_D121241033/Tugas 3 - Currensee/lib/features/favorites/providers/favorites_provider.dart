import 'package:flutter/foundation.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../data/models/favorite_pair_model.dart';
import '../../../data/repositories/currency_repository.dart';

/// State manager for Favorite Currency Pairs with local persistence.
class FavoritesProvider extends ChangeNotifier {
  FavoritesProvider(this._repository);

  final CurrencyRepository _repository;

  List<FavoritePairModel> _favorites = [];
  final Map<String, RateFetchResult<ExchangeRateModel>> _rates = {};
  final Map<String, String> _pairErrors = {};
  bool _isLoading = false;

  List<FavoritePairModel> get favorites => _favorites;
  bool get isLoading => _isLoading;

  RateFetchResult<ExchangeRateModel>? rateFor(String base, String quote) {
    return _rates['${base.toUpperCase()}_${quote.toUpperCase()}'];
  }

  String? errorFor(String base, String quote) {
    return _pairErrors['${base.toUpperCase()}_${quote.toUpperCase()}'];
  }

  bool isFavorite(String base, String quote) {
    final b = base.toUpperCase();
    final q = quote.toUpperCase();
    return _favorites.any((f) => f.base == b && f.quote == q);
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    _favorites = await _repository.loadFavorites();
    await refreshRates();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> refreshRates() async {
    _isLoading = true;
    _pairErrors.clear();
    notifyListeners();

    await Future.wait(
      _favorites.map((pair) async {
        try {
          final result = await _repository.getPairRate(pair.base, pair.quote);
          _rates[pair.id] = result;
        } catch (e) {
          _pairErrors[pair.id] = e.toString();
        }
      }),
    );

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> addFavorite(String base, String quote) async {
    final b = base.toUpperCase();
    final q = quote.toUpperCase();
    if (b == q || isFavorite(b, q)) return false;

    final pair = FavoritePairModel(
      base: b,
      quote: q,
      createdAt: DateTime.now(),
    );
    _favorites = [pair, ..._favorites];
    notifyListeners();

    await _repository.saveFavorites(_favorites);

    try {
      final result = await _repository.getPairRate(b, q);
      _rates[pair.id] = result;
      _pairErrors.remove(pair.id);
    } catch (e) {
      _pairErrors[pair.id] = e.toString();
    }
    notifyListeners();
    return true;
  }

  Future<void> removeFavorite(String base, String quote) async {
    final b = base.toUpperCase();
    final q = quote.toUpperCase();
    _favorites = _favorites
        .where((f) => !(f.base == b && f.quote == q))
        .toList();
    _rates.remove('${b}_$q');
    _pairErrors.remove('${b}_$q');
    notifyListeners();
    await _repository.saveFavorites(_favorites);
  }

  Future<bool> toggleFavorite(String base, String quote) async {
    if (isFavorite(base, quote)) {
      await removeFavorite(base, quote);
      return false;
    } else {
      await addFavorite(base, quote);
      return true;
    }
  }
}
