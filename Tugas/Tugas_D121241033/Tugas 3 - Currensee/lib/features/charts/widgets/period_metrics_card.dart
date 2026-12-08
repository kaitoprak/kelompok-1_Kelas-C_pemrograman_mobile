import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/number_formatter.dart';

/// Displays latest rate, previous (period start) rate, and percentage change.
class PeriodMetricsCard extends StatelessWidget {
  const PeriodMetricsCard({
    super.key,
    required this.baseCode,
    required this.targetCode,
    required this.latestRate,
    required this.previousRate,
    required this.percentChange,
    required this.periodHigh,
    required this.periodLow,
    required this.latestDate,
    required this.previousDate,
    required this.rangeLabel,
    required this.numberFormat,
  });

  final String baseCode;
  final String targetCode;
  final double latestRate;
  final double previousRate;
  final double percentChange;
  final double periodHigh;
  final double periodLow;
  final String latestDate;
  final String previousDate;
  final String rangeLabel;
  final NumberFormatPreference numberFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPositive = percentChange >= 0;
    final changeColor = isPositive ? AppColors.positive : AppColors.negative;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Latest Rate (${DateFormatter.formatApiDate(latestDate)})',
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '1 $baseCode = ${NumberFormatter.formatRate(latestRate, preference: numberFormat)} $targetCode',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: changeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPositive
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        size: 16,
                        color: changeColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        NumberFormatter.formatPercentChange(percentChange),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: changeColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: theme.colorScheme.outlineVariant),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MetricItem(
                    label: 'Previous ($rangeLabel ago)',
                    value: NumberFormatter.formatRate(
                      previousRate,
                      preference: numberFormat,
                    ),
                    sublabel: DateFormatter.formatApiDate(previousDate),
                  ),
                ),
                Expanded(
                  child: _MetricItem(
                    label: 'Period Low',
                    value: NumberFormatter.formatRate(
                      periodLow,
                      preference: numberFormat,
                    ),
                  ),
                ),
                Expanded(
                  child: _MetricItem(
                    label: 'Period High',
                    value: NumberFormatter.formatRate(
                      periodHigh,
                      preference: numberFormat,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  const _MetricItem({
    required this.label,
    required this.value,
    this.sublabel,
  });

  final String label;
  final String value;
  final String? sublabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (sublabel != null)
          Text(
            sublabel!,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
          ),
      ],
    );
  }
}
