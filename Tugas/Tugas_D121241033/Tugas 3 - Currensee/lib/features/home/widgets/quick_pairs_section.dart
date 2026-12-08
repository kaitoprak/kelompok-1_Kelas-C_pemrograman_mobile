import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../shared/widgets/currency_badge.dart';
import '../../../shared/widgets/state_views.dart';

/// Displays quick-access currency pairs with real reference rates.
class QuickPairsSection extends StatelessWidget {
  const QuickPairsSection({
    super.key,
    required this.quickRates,
    required this.activeSource,
    required this.activeTarget,
    required this.numberFormat,
    required this.isLoading,
    required this.onSelectPair,
  });

  final Map<String, ExchangeRateModel> quickRates;
  final String activeSource;
  final String activeTarget;
  final NumberFormatPreference numberFormat;
  final bool isLoading;
  final void Function(String source, String target) onSelectPair;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Quick Currency Pairs',
              style: theme.textTheme.titleMedium,
            ),
            Text(
              'Tap to convert',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (isLoading && quickRates.isEmpty)
          const Row(
            children: [
              Expanded(child: SkeletonBox(height: 92, borderRadius: 16)),
              SizedBox(width: 12),
              Expanded(child: SkeletonBox(height: 92, borderRadius: 16)),
            ],
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: AppConstants.defaultQuickPairs.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 94,
            ),
            itemBuilder: (context, index) {
              final pair = AppConstants.defaultQuickPairs[index];
              final base = pair[0];
              final quote = pair[1];
              final rateModel = quickRates['${base}_$quote'];
              final isSelected = activeSource == base && activeTarget == quote;

              return Material(
                color: isSelected
                    ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
                    : theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  onTap: () => onSelectPair(base, quote),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.secondary
                            : theme.colorScheme.outlineVariant,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            CurrencyBadge(code: base, size: 26),
                            const SizedBox(width: 6),
                            CurrencyBadge(code: quote, size: 26),
                            const Spacer(),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$base / $quote',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              rateModel != null
                                  ? NumberFormatter.formatRate(
                                      rateModel.rate,
                                      preference: numberFormat,
                                    )
                                  : 'Tap to load',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
