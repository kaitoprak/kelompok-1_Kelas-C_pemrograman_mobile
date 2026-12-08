import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_colors.dart';
import '../../../data/models/currency_model.dart';
import '../../../shared/widgets/currency_badge.dart';

/// Base currency selector and filter chip bar for the Rates Explorer screen.
class BaseCurrencyBar extends StatelessWidget {
  const BaseCurrencyBar({
    super.key,
    required this.baseCurrency,
    required this.popularOnly,
    required this.onPickBase,
    required this.onTogglePopular,
  });

  final CurrencyModel baseCurrency;
  final bool popularOnly;
  final VoidCallback onPickBase;
  final ValueChanged<bool> onTogglePopular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: InkWell(
            onTap: onPickBase,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  CurrencyBadge(
                    code: baseCurrency.code,
                    type: baseCurrency.type,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Base Currency',
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${baseCurrency.code} • ${baseCurrency.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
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
                      color: AppColors.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Change',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppColors.secondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            ChoiceChip(
              label: const Text('Popular Currencies'),
              selected: popularOnly,
              onSelected: (_) => onTogglePopular(true),
              showCheckmark: false,
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('All Currencies'),
              selected: !popularOnly,
              onSelected: (_) => onTogglePopular(false),
              showCheckmark: false,
            ),
          ],
        ),
      ],
    );
  }
}
