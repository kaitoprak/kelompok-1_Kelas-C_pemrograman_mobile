import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/date_formatter.dart';

/// Displays the reference-rate attribution, date, and offline cache indicator.
class ReferenceRateBanner extends StatelessWidget {
  const ReferenceRateBanner({
    super.key,
    this.rateDate,
    this.isFromCache = false,
    this.onTapInfo,
  });

  final String? rateDate;
  final bool isFromCache;
  final VoidCallback? onTapInfo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedDate =
        rateDate != null && rateDate!.isNotEmpty
            ? DateFormatter.formatApiDate(rateDate!)
            : 'Pending sync';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isFromCache
            ? Colors.amber.withValues(alpha: 0.12)
            : theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isFromCache
              ? Colors.amber.withValues(alpha: 0.45)
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isFromCache
                ? Icons.cloud_off_rounded
                : Icons.verified_outlined,
            size: 18,
            color: isFromCache
                ? Colors.amber.shade800
                : AppColors.secondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFromCache
                      ? 'Offline mode • Cached reference rate ($formattedDate)'
                      : 'Reference Rate • Updated $formattedDate',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Institutional daily reference data via Frankfurter — not live trading prices',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
          if (onTapInfo != null)
            IconButton(
              onPressed: onTapInfo,
              icon: const Icon(Icons.info_outline_rounded, size: 18),
              visualDensity: VisualDensity.compact,
              tooltip: 'About reference rates',
            ),
        ],
      ),
    );
  }
}
