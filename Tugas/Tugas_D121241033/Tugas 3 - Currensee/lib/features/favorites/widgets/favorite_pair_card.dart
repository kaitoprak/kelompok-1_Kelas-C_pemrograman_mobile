import 'package:material_ui/material_ui.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/currency_model.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../data/models/favorite_pair_model.dart';
import '../../../shared/widgets/currency_badge.dart';
import '../../../shared/widgets/state_views.dart';

/// Card showing a saved favorite currency pair and its latest reference rate.
class FavoritePairCard extends StatelessWidget {
  const FavoritePairCard({
    super.key,
    required this.pair,
    required this.baseCurrency,
    required this.quoteCurrency,
    required this.numberFormat,
    required this.isLoading,
    required this.onTap,
    required this.onRemove,
    this.rateResult,
    this.error,
  });

  final FavoritePairModel pair;
  final CurrencyModel baseCurrency;
  final CurrencyModel quoteCurrency;
  final NumberFormatPreference numberFormat;
  final bool isLoading;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final RateFetchResult<ExchangeRateModel>? rateResult;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rate = rateResult?.data;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 62,
                height: 42,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      child: CurrencyBadge(
                        code: baseCurrency.code,
                        type: baseCurrency.type,
                        size: 38,
                      ),
                    ),
                    Positioned(
                      left: 22,
                      top: 4,
                      child: CurrencyBadge(
                        code: quoteCurrency.code,
                        type: quoteCurrency.type,
                        size: 38,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pair.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rate != null
                          ? '${DateFormatter.formatApiDate(rate.date)}${rateResult!.isFromCache ? ' • Cached' : ''}'
                          : error != null
                              ? 'Rate unavailable'
                              : '${baseCurrency.name} → ${quoteCurrency.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: error != null && rate == null
                            ? theme.colorScheme.error
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isLoading && rate == null)
                const SkeletonBox(width: 80, height: 24)
              else if (rate != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      NumberFormatter.formatRate(
                        rate.rate,
                        preference: numberFormat,
                      ),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '1 ${pair.base}',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove favorite',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
