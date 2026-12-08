import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/currency_repository.dart';
import 'features/charts/providers/charts_provider.dart';
import 'features/favorites/providers/favorites_provider.dart';
import 'features/home/providers/converter_provider.dart';
import 'features/navigation/main_shell.dart';
import 'features/rates/providers/rates_provider.dart';
import 'features/settings/providers/settings_provider.dart';

/// Root MaterialApp configuration with Provider dependency injection.
class CurrenSeeApp extends StatelessWidget {
  const CurrenSeeApp({
    super.key,
    required this.repository,
  });

  final CurrencyRepository repository;

  @override
  Widget build(BuildContext context) {
    final initialSettings = repository.loadSettings();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(repository),
        ),
        ChangeNotifierProvider(
          create: (_) => ConverterProvider(
            repository,
            initialSource: initialSettings.defaultBaseCurrency,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => RatesProvider(
            repository,
            initialBase: initialSettings.defaultBaseCurrency,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ChartsProvider(
            repository,
            initialBase: initialSettings.defaultBaseCurrency,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => FavoritesProvider(repository),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settings.themeMode,
            home: const MainShell(),
          );
        },
      ),
    );
  }
}
