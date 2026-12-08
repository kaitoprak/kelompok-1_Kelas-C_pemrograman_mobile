import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../charts/providers/charts_provider.dart';
import '../charts/screens/charts_screen.dart';
import '../favorites/providers/favorites_provider.dart';
import '../favorites/screens/favorites_screen.dart';
import '../home/providers/converter_provider.dart';
import '../home/screens/home_screen.dart';
import '../rates/providers/rates_provider.dart';
import '../rates/screens/rates_screen.dart';
import '../settings/providers/settings_provider.dart';
import '../settings/screens/settings_screen.dart';

/// Root 5-tab navigation shell for CurrenSee.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SettingsProvider>().loadCurrencies();
      context.read<ConverterProvider>().initialize();
      context.read<RatesProvider>().initialize();
      context.read<ChartsProvider>().initialize();
      context.read<FavoritesProvider>().initialize();
    });
  }

  void _navigateToTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(onNavigateToTab: _navigateToTab),
      RatesScreen(onNavigateToTab: _navigateToTab),
      const ChartsScreen(),
      FavoritesScreen(onNavigateToTab: _navigateToTab),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
              width: 1,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _navigateToTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.currency_exchange_outlined),
              selectedIcon: Icon(Icons.currency_exchange_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.public_outlined),
              selectedIcon: Icon(Icons.public_rounded),
              label: 'Rates',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart_outlined),
              selectedIcon: Icon(Icons.show_chart_rounded),
              label: 'Charts',
            ),
            NavigationDestination(
              icon: Icon(Icons.star_outline_rounded),
              selectedIcon: Icon(Icons.star_rounded),
              label: 'Favorites',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
