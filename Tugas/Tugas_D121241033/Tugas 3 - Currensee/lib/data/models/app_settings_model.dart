import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/number_formatter.dart';

/// Persisted user preferences for CurrenSee.
class AppSettingsModel {
  const AppSettingsModel({
    this.defaultBaseCurrency = AppConstants.defaultSourceCurrency,
    this.themeMode = ThemeMode.system,
    this.numberFormat = NumberFormatPreference.usCommaDot,
  });

  final String defaultBaseCurrency;
  final ThemeMode themeMode;
  final NumberFormatPreference numberFormat;

  AppSettingsModel copyWith({
    String? defaultBaseCurrency,
    ThemeMode? themeMode,
    NumberFormatPreference? numberFormat,
  }) {
    return AppSettingsModel(
      defaultBaseCurrency: defaultBaseCurrency ?? this.defaultBaseCurrency,
      themeMode: themeMode ?? this.themeMode,
      numberFormat: numberFormat ?? this.numberFormat,
    );
  }

  factory AppSettingsModel.fromJson(Map<String, dynamic> json) {
    return AppSettingsModel(
      defaultBaseCurrency: (json['defaultBaseCurrency'] ??
              AppConstants.defaultSourceCurrency)
          .toString()
          .toUpperCase(),
      themeMode: _parseThemeMode(json['themeMode']?.toString()),
      numberFormat: NumberFormatPreference.fromName(
        json['numberFormat']?.toString(),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'defaultBaseCurrency': defaultBaseCurrency,
        'themeMode': themeMode.name,
        'numberFormat': numberFormat.name,
      };

  static ThemeMode _parseThemeMode(String? value) {
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.system,
    );
  }
}
