import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/country_model.dart';

class CountryLocalCache {
  CountryLocalCache({SharedPreferences? preferences})
      : _preferences = preferences;

  static const _storageKey = 'world_explorer.countries_cache.v1';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<void> save(List<CountryModel> countries) async {
    final prefs = await _prefs();
    final payload = jsonEncode(
      countries.map((country) => country.toJson()).toList(growable: false),
    );
    await prefs.setString(_storageKey, payload);
  }

  Future<List<CountryModel>?> load() async {
    final prefs = await _prefs();
    final payload = prefs.getString(_storageKey);
    if (payload == null || payload.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(payload);
      if (decoded is! List) {
        return null;
      }

      final countries = <CountryModel>[];
      for (final item in decoded) {
        if (item is! Map) {
          continue;
        }
        try {
          countries.add(
            CountryModel.fromStorageJson(Map<String, dynamic>.from(item)),
          );
        } on FormatException {
          continue;
        }
      }

      if (countries.isEmpty) {
        return null;
      }
      return countries;
    } on FormatException {
      return null;
    }
  }
}
