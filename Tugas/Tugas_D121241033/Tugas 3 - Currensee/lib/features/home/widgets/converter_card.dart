import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/currency_model.dart';
import '../../../data/models/exchange_rate_model.dart';
import '../../../shared/widgets/currency_badge.dart';
import '../../../shared/widgets/state_views.dart';

/// Primary currency converter card with source/target selectors, swap animation,
/// amount input validation, and rate breakdown.
class ConverterCard extends StatefulWidget {
  const ConverterCard({
    super.key,
    required this.sourceCurrency,
    required this.targetCurrency,
    required this.amountController,
    required this.onAmountChanged,
    required this.onPresetAmount,
    required this.onPickSource,
    required this.onPickTarget,
    required this.onSwap,
    required this.onViewChart,
    required this.swapCount,
    required this.numberFormat,
    this.convertedAmount,
    this.rate,
    this.validationError,
    this.isLoading = false,
  });

  final CurrencyModel sourceCurrency;
  final CurrencyModel targetCurrency;
  final TextEditingController amountController;
  final ValueChanged<String> onAmountChanged;
  final ValueChanged<String> onPresetAmount;
  final VoidCallback onPickSource;
  final VoidCallback onPickTarget;
  final VoidCallback onSwap;
  final VoidCallback onViewChart;
  final int swapCount;
  final NumberFormatPreference numberFormat;
  final double? convertedAmount;
  final ExchangeRateModel? rate;
  final String? validationError;
  final bool isLoading;

  @override
  State<ConverterCard> createState() => _ConverterCardState();
}

class _ConverterCardState extends State<ConverterCard> {
  static const List<String> _presetAmounts = ['1', '10', '100', '1000'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final formattedResult = widget.convertedAmount != null
        ? NumberFormatter.formatAmount(
            widget.convertedAmount!,
            widget.targetCurrency.code,
            preference: widget.numberFormat,
          )
        : '—';

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- Source Currency & Input ---
          Text(
            'Amount to convert',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: widget.validationError != null
                    ? theme.colorScheme.error
                    : theme.colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                _CurrencySelectorPill(
                  currency: widget.sourceCurrency,
                  onTap: widget.onPickSource,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: widget.amountController,
                    onChanged: widget.onAmountChanged,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: '0.00',
                      isDense: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (widget.validationError != null) ...[
            const SizedBox(height: 6),
            Text(
              widget.validationError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 10),
          // Preset amount chips
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _presetAmounts.map((preset) {
              final active = widget.amountController.text.trim() == preset;
              return ChoiceChip(
                label: Text(
                  preset == '1000' ? '1,000' : preset,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: active
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                selected: active,
                showCheckmark: false,
                selectedColor: AppColors.primary,
                backgroundColor: theme.colorScheme.surfaceContainer,
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => widget.onPresetAmount(preset),
              );
            }).toList(),
          ),

          // --- Swap Divider ---
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Divider(color: theme.colorScheme.outlineVariant),
                Material(
                  color: AppColors.primary,
                  shape: const CircleBorder(),
                  elevation: 3,
                  child: InkWell(
                    onTap: widget.onSwap,
                    customBorder: const CircleBorder(),
                    child: Padding(
                      padding: const EdgeInsets.all(11),
                      child: AnimatedRotation(
                        turns: widget.swapCount * 0.5,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutBack,
                        child: const Icon(
                          Icons.swap_vert_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // --- Target Currency & Output ---
          Text(
            'Converted amount',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceMuted
                  : AppColors.primaryContainerLight.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.secondary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                _CurrencySelectorPill(
                  currency: widget.targetCurrency,
                  onTap: widget.onPickTarget,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: widget.isLoading && widget.rate == null
                      ? const Align(
                          alignment: Alignment.centerRight,
                          child: SkeletonBox(width: 120, height: 28),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: FittedBox(
                                key: ValueKey(formattedResult),
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  formattedResult,
                                  style:
                                      theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? Colors.white
                                        : AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                            if (widget.convertedAmount != null)
                              GestureDetector(
                                onTap: () {
                                  Clipboard.setData(
                                    ClipboardData(text: formattedResult),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Copied $formattedResult ${widget.targetCurrency.code}',
                                      ),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.copy_rounded,
                                        size: 12,
                                        color: theme.colorScheme.secondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Copy',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: theme.colorScheme.secondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),

          // --- Exchange Rate Info Strip ---
          if (widget.rate != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '1 ${widget.rate!.base} = ${NumberFormatter.formatRate(widget.rate!.rate, preference: widget.numberFormat)} ${widget.rate!.quote}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.rate!.rate > 0)
                          Text(
                            '1 ${widget.rate!.quote} = ${NumberFormatter.formatRate(1 / widget.rate!.rate, preference: widget.numberFormat)} ${widget.rate!.base}',
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onViewChart,
                    icon: const Icon(Icons.show_chart_rounded, size: 18),
                    label: const Text('Chart'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.secondary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CurrencySelectorPill extends StatelessWidget {
  const _CurrencySelectorPill({
    required this.currency,
    required this.onTap,
  });

  final CurrencyModel currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CurrencyBadge(
              code: currency.code,
              type: currency.type,
              size: 40,
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      currency.code,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                  ],
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    currency.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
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
