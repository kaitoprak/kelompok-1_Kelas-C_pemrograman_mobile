import 'package:material_ui/material_ui.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/currency_model.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../shared/widgets/currency_badge.dart';

/// Displays a single exchange rate row in the Rates Explorer.
class RateListTile extends StatelessWidget {
  const RateListTile({
    super.key,
    required this.rate,
    required this.quoteCurrency,
    required this.numberFormat,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final ExchangeRateModel rate;
  final CurrencyModel quoteCurrency;
  final NumberFormatPreference numberFormat;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedRate = NumberFormatter.formatRate(
      rate.rate,
      preference: numberFormat,
    );

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              CurrencyBadge(
                code: quoteCurrency.code,
                type: quoteCurrency.type,
                size: 42,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quoteCurrency.code,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      quoteCurrency.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formattedRate,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '1 ${rate.base}',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: onToggleFavorite,
                visualDensity: VisualDensity.compact,
                tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFavorite
                      ? Colors.amber.shade600
                      : theme.colorScheme.onSurfaceVariant,
                  size: 21,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
