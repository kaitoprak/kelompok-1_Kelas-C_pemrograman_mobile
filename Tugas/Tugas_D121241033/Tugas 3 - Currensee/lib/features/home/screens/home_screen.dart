import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/currency_picker_sheet.dart';
import '../../../shared/widgets/reference_rate_banner.dart';
import '../../../shared/widgets/state_views.dart';
import '../../charts/providers/charts_provider.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/converter_provider.dart';
import '../widgets/converter_card.dart';
import '../widgets/currensee_header.dart';
import '../widgets/quick_pairs_section.dart';

/// Home tab: Currency converter dashboard.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onNavigateToTab,
  });

  final ValueChanged<int> onNavigateToTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _amountController;

  @override
  void initState() {
    super.initState();
    final converter = context.read<ConverterProvider>();
    _amountController = TextEditingController(text: converter.amountRaw);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _showReferenceRateInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('About Reference Rates'),
        content: const Text(
          '${AppConstants.referenceRateNotice}\n\n'
          '${AppConstants.apiAttribution}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final converter = context.watch<ConverterProvider>();
    final settings = context.watch<SettingsProvider>();
    final favorites = context.watch<FavoritesProvider>();

    final sourceCurrency = settings.currencyByCode(converter.sourceCurrency);
    final targetCurrency = settings.currencyByCode(converter.targetCurrency);
    final isFav = favorites.isFavorite(
      converter.sourceCurrency,
      converter.targetCurrency,
    );

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: converter.refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CurrenseeHeader(
                      isLoading: converter.isLoading,
                      isFavorite: isFav,
                      onRefresh: converter.refresh,
                      onToggleFavorite: () async {
                        final added = await favorites.toggleFavorite(
                          converter.sourceCurrency,
                          converter.targetCurrency,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              added
                                  ? 'Saved ${converter.sourceCurrency} / ${converter.targetCurrency} to Favorites'
                                  : 'Removed ${converter.sourceCurrency} / ${converter.targetCurrency} from Favorites',
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    ReferenceRateBanner(
                      rateDate: converter.currentRate?.date,
                      isFromCache: converter.isFromCache,
                      onTapInfo: () => _showReferenceRateInfo(context),
                    ),
                    const SizedBox(height: 16),
                    if (converter.errorMessage != null &&
                        converter.currentRate == null)
                      ErrorStateCard(
                        title: 'Unable to fetch exchange rate',
                        message: converter.errorMessage!,
                        onRetry: converter.refresh,
                      )
                    else ...[
                      if (converter.errorMessage != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: Theme.of(context).colorScheme.error,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  converter.errorMessage!,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              TextButton(
                                onPressed: converter.refresh,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      ConverterCard(
                        sourceCurrency: sourceCurrency,
                        targetCurrency: targetCurrency,
                        amountController: _amountController,
                        onAmountChanged: converter.updateAmount,
                        onPresetAmount: (val) {
                          _amountController.text = val;
                          _amountController.selection =
                              TextSelection.fromPosition(
                            TextPosition(offset: val.length),
                          );
                          converter.updateAmount(val);
                        },
                        onPickSource: () async {
                          final picked = await CurrencyPickerSheet.show(
                            context,
                            selectedCode: converter.sourceCurrency,
                            title: 'Select Source Currency',
                          );
                          if (picked != null) {
                            await converter.setSourceCurrency(picked);
                          }
                        },
                        onPickTarget: () async {
                          final picked = await CurrencyPickerSheet.show(
                            context,
                            selectedCode: converter.targetCurrency,
                            title: 'Select Destination Currency',
                          );
                          if (picked != null) {
                            await converter.setTargetCurrency(picked);
                          }
                        },
                        onSwap: converter.swapCurrencies,
                        onViewChart: () {
                          context.read<ChartsProvider>().setPair(
                                converter.sourceCurrency,
                                converter.targetCurrency,
                              );
                          widget.onNavigateToTab(2);
                        },
                        swapCount: converter.swapCount,
                        numberFormat: settings.numberFormat,
                        convertedAmount: converter.convertedAmount,
                        rate: converter.currentRate,
                        validationError: converter.validationError,
                        isLoading: converter.isLoading,
                      ),
                    ],
                    const SizedBox(height: 24),
                    QuickPairsSection(
                      quickRates: converter.quickRates,
                      activeSource: converter.sourceCurrency,
                      activeTarget: converter.targetCurrency,
                      numberFormat: settings.numberFormat,
                      isLoading: converter.isLoading,
                      onSelectPair: converter.selectPair,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
