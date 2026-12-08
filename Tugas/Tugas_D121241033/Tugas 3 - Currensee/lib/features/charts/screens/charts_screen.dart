import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/currency_badge.dart';
import '../../../shared/widgets/currency_picker_sheet.dart';
import '../../../shared/widgets/reference_rate_banner.dart';
import '../../../shared/widgets/state_views.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/charts_provider.dart';
import '../widgets/period_metrics_card.dart';
import '../widgets/range_selector.dart';
import '../widgets/rate_history_chart.dart';

/// Charts tab: Historical exchange rate visualization and change metrics.
class ChartsScreen extends StatelessWidget {
  const ChartsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final charts = context.watch<ChartsProvider>();
    final settings = context.watch<SettingsProvider>();

    final baseModel = settings.currencyByCode(charts.baseCurrency);
    final targetModel = settings.currencyByCode(charts.targetCurrency);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historical Charts'),
        actions: [
          IconButton(
            onPressed: charts.isLoading ? null : charts.fetchHistory,
            tooltip: 'Refresh historical data',
            icon: charts.isLoading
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
        onRefresh: charts.fetchHistory,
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
                      rateDate: charts.latestDate,
                      isFromCache: charts.isFromCache,
                    ),
                    const SizedBox(height: 14),
                    // Pair Selector Row
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              child: _PairPickerButton(
                                label: 'Base',
                                code: baseModel.code,
                                type: baseModel.type,
                                onTap: () async {
                                  final picked =
                                      await CurrencyPickerSheet.show(
                                    context,
                                    selectedCode: charts.baseCurrency,
                                    title: 'Select Base Currency',
                                  );
                                  if (picked != null) {
                                    await charts.setBaseCurrency(picked);
                                  }
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: IconButton.filledTonal(
                                onPressed: charts.swapCurrencies,
                                tooltip: 'Swap chart currencies',
                                icon: const Icon(Icons.swap_horiz_rounded),
                              ),
                            ),
                            Expanded(
                              child: _PairPickerButton(
                                label: 'Target',
                                code: targetModel.code,
                                type: targetModel.type,
                                onTap: () async {
                                  final picked =
                                      await CurrencyPickerSheet.show(
                                    context,
                                    selectedCode: charts.targetCurrency,
                                    title: 'Select Target Currency',
                                  );
                                  if (picked != null) {
                                    await charts.setTargetCurrency(picked);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    RangeSelector(
                      selectedRange: charts.range,
                      onSelect: charts.setRange,
                    ),
                    const SizedBox(height: 16),
                    if (charts.isLoading && charts.points.isEmpty)
                      const Column(
                        children: [
                          SkeletonBox(height: 148, borderRadius: 20),
                          SizedBox(height: 14),
                          SkeletonBox(height: 290, borderRadius: 20),
                        ],
                      )
                    else if (charts.errorMessage != null &&
                        charts.points.isEmpty)
                      ErrorStateCard(
                        title: 'Unable to load historical data',
                        message: charts.errorMessage!,
                        onRetry: charts.fetchHistory,
                      )
                    else if (charts.points.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.show_chart_rounded,
                        title: 'No historical data available',
                        subtitle:
                            'Try another currency pair or a wider date range.',
                      )
                    else ...[
                      PeriodMetricsCard(
                        baseCode: charts.baseCurrency,
                        targetCode: charts.targetCurrency,
                        latestRate: charts.latestRate!,
                        previousRate: charts.previousRate!,
                        percentChange: charts.percentChange ?? 0.0,
                        periodHigh: charts.periodHigh!,
                        periodLow: charts.periodLow!,
                        latestDate: charts.latestDate!,
                        previousDate: charts.previousDate!,
                        rangeLabel: charts.range.fullLabel,
                        numberFormat: settings.numberFormat,
                      ),
                      const SizedBox(height: 14),
                      RateHistoryChart(
                        points: charts.points,
                        baseCode: charts.baseCurrency,
                        targetCode: charts.targetCurrency,
                        range: charts.range,
                        numberFormat: settings.numberFormat,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Touch or drag across the chart to inspect daily reference rates.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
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

class _PairPickerButton extends StatelessWidget {
  const _PairPickerButton({
    required this.label,
    required this.code,
    required this.type,
    required this.onTap,
  });

  final String label;
  final String code;
  final String type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            CurrencyBadge(code: code, type: type, size: 34),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                  ),
                  Text(
                    code,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}
