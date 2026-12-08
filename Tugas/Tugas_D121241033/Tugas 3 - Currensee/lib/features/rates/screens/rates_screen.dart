import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/currency_picker_sheet.dart';
import '../../../shared/widgets/reference_rate_banner.dart';
import '../../../shared/widgets/state_views.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../home/providers/converter_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/rates_provider.dart';
import '../widgets/base_currency_bar.dart';
import '../widgets/rate_list_tile.dart';

/// Rates tab: Exchange rate explorer across popular and global currencies.
class RatesScreen extends StatefulWidget {
  const RatesScreen({
    super.key,
    required this.onNavigateToTab,
  });

  final ValueChanged<int> onNavigateToTab;

  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratesProvider = context.watch<RatesProvider>();
    final settings = context.watch<SettingsProvider>();
    final favorites = context.watch<FavoritesProvider>();

    final baseModel = settings.currencyByCode(ratesProvider.baseCurrency);
    final visibleRates = ratesProvider.filteredRates(settings.currencies);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exchange Rates'),
        actions: [
          IconButton(
            onPressed: ratesProvider.isLoading ? null : ratesProvider.fetchRates,
            tooltip: 'Refresh rates',
            icon: ratesProvider.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: ratesProvider.fetchRates,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReferenceRateBanner(
                      rateDate: ratesProvider.latestDate,
                      isFromCache: ratesProvider.isFromCache,
                    ),
                    const SizedBox(height: 14),
                    BaseCurrencyBar(
                      baseCurrency: baseModel,
                      popularOnly: ratesProvider.popularOnly,
                      onPickBase: () async {
                        final picked = await CurrencyPickerSheet.show(
                          context,
                          selectedCode: ratesProvider.baseCurrency,
                          title: 'Select Base Currency',
                        );
                        if (picked != null) {
                          await ratesProvider.setBaseCurrency(picked);
                        }
                      },
                      onTogglePopular: ratesProvider.setPopularOnly,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: ratesProvider.setSearchQuery,
                      decoration: InputDecoration(
                        hintText: 'Search currency code or name...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: ratesProvider.searchQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  ratesProvider.setSearchQuery('');
                                },
                                icon: const Icon(Icons.clear_rounded),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (ratesProvider.isLoading && ratesProvider.rates.isEmpty)
                      const RatesListSkeleton(itemCount: 8)
                    else if (ratesProvider.errorMessage != null &&
                        ratesProvider.rates.isEmpty)
                      ErrorStateCard(
                        title: 'Could not load exchange rates',
                        message: ratesProvider.errorMessage!,
                        onRetry: ratesProvider.fetchRates,
                      )
                    else if (visibleRates.isEmpty)
                      EmptyStateCard(
                        icon: Icons.search_off_rounded,
                        title: 'No matching currencies',
                        subtitle:
                            'No exchange rates matched "${ratesProvider.searchQuery}".',
                        actionLabel: ratesProvider.searchQuery.isNotEmpty
                            ? 'Clear Search'
                            : null,
                        onAction: ratesProvider.searchQuery.isNotEmpty
                            ? () {
                                _searchController.clear();
                                ratesProvider.setSearchQuery('');
                              }
                            : null,
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          '${visibleRates.length} reference rates against ${ratesProvider.baseCurrency}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      ...visibleRates.map((rate) {
                        final quoteModel = settings.currencyByCode(rate.quote);
                        final isFav = favorites.isFavorite(
                          rate.base,
                          rate.quote,
                        );

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: RateListTile(
                            rate: rate,
                            quoteCurrency: quoteModel,
                            numberFormat: settings.numberFormat,
                            isFavorite: isFav,
                            onTap: () {
                              context.read<ConverterProvider>().selectPair(
                                    rate.base,
                                    rate.quote,
                                  );
                              widget.onNavigateToTab(0);
                            },
                            onToggleFavorite: () async {
                              final added = await favorites.toggleFavorite(
                                rate.base,
                                rate.quote,
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    added
                                        ? 'Added ${rate.base} / ${rate.quote} to Favorites'
                                        : 'Removed ${rate.base} / ${rate.quote} from Favorites',
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
