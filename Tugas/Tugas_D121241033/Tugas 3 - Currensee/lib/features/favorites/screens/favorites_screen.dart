import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../data/models/favorite_pair_model.dart';
import '../../../shared/widgets/currency_badge.dart';
import '../../../shared/widgets/reference_rate_banner.dart';
import '../../../shared/widgets/state_views.dart';
import '../../charts/providers/charts_provider.dart';
import '../../home/providers/converter_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/favorites_provider.dart';
import '../widgets/add_favorite_sheet.dart';
import '../widgets/favorite_pair_card.dart';

/// Favorites tab: Saved currency pairs with quick conversion details.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({
    super.key,
    required this.onNavigateToTab,
  });

  final ValueChanged<int> onNavigateToTab;

  Future<void> _openAddSheet(BuildContext context) async {
    final result = await AddFavoriteSheet.show(context);
    if (result == null || !context.mounted) return;

    final (base, quote) = result;
    final favorites = context.read<FavoritesProvider>();
    final added = await favorites.addFavorite(base, quote);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? 'Added $base / $quote to Favorites'
              : '$base / $quote is already in Favorites',
        ),
      ),
    );
  }

  void _showPairDetails(
    BuildContext context,
    FavoritePairModel pair,
    ExchangeRateModel? rate,
  ) {
    final theme = Theme.of(context);
    final settings = context.read<SettingsProvider>();
    final numFmt = settings.numberFormat;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final sampleAmounts = [1.0, 10.0, 100.0, 1000.0];
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  CurrencyBadge(code: pair.base, size: 38),
                  const SizedBox(width: 8),
                  CurrencyBadge(code: pair.quote, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pair.label,
                          style: theme.textTheme.titleLarge,
                        ),
                        Text(
                          rate != null
                              ? 'Reference rate as of ${DateFormatter.formatApiDate(rate.date)}'
                              : 'Latest reference rate unavailable offline',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (rate != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: sampleAmounts.map((amt) {
                      final converted = amt * rate.rate;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${NumberFormatter.formatAmount(amt, pair.base, preference: numFmt, overrideDecimals: 0)} ${pair.base}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${NumberFormatter.formatAmount(converted, pair.quote, preference: numFmt)} ${pair.quote}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                if (rate.rate > 0)
                  Text(
                    'Inverse: 1 ${pair.quote} = ${NumberFormatter.formatRate(1 / rate.rate, preference: numFmt)} ${pair.base}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        context.read<ChartsProvider>().setPair(
                              pair.base,
                              pair.quote,
                            );
                        onNavigateToTab(2);
                      },
                      icon: const Icon(Icons.show_chart_rounded),
                      label: const Text('View Chart'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        context.read<ConverterProvider>().selectPair(
                              pair.base,
                              pair.quote,
                            );
                        onNavigateToTab(0);
                      },
                      icon: const Icon(Icons.currency_exchange_rounded),
                      label: const Text('Convert'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesProvider>();
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorite Pairs'),
        actions: [
          IconButton(
            onPressed: favorites.isLoading ? null : favorites.refreshRates,
            tooltip: 'Refresh favorite rates',
            icon: favorites.isLoading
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Pair'),
      ),
      body: RefreshIndicator(
        onRefresh: favorites.refreshRates,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 90),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const ReferenceRateBanner(),
                    const SizedBox(height: 16),
                    if (favorites.favorites.isEmpty)
                      EmptyStateCard(
                        icon: Icons.star_outline_rounded,
                        title: 'No favorite pairs yet',
                        subtitle:
                            'Save pairs like USD / IDR or EUR / IDR to track their reference rates quickly.',
                        actionLabel: 'Add Favorite Pair',
                        onAction: () => _openAddSheet(context),
                      )
                    else
                      ...favorites.favorites.map((pair) {
                        final baseModel = settings.currencyByCode(pair.base);
                        final quoteModel = settings.currencyByCode(pair.quote);
                        final rateRes = favorites.rateFor(pair.base, pair.quote);
                        final err = favorites.errorFor(pair.base, pair.quote);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: FavoritePairCard(
                            pair: pair,
                            baseCurrency: baseModel,
                            quoteCurrency: quoteModel,
                            numberFormat: settings.numberFormat,
                            isLoading: favorites.isLoading,
                            rateResult: rateRes,
                            error: err,
                            onTap: () => _showPairDetails(
                              context,
                              pair,
                              rateRes?.data,
                            ),
                            onRemove: () async {
                              await favorites.removeFavorite(
                                pair.base,
                                pair.quote,
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Removed ${pair.label} from Favorites',
                                  ),
                                  action: SnackBarAction(
                                    label: 'Undo',
                                    onPressed: () {
                                      favorites.addFavorite(
                                        pair.base,
                                        pair.quote,
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      }),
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
