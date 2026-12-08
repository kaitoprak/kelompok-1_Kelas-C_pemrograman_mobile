import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/currency_badge.dart';
import '../../../shared/widgets/currency_picker_sheet.dart';
import '../../settings/providers/settings_provider.dart';

/// Modal bottom sheet to add a new favorite currency pair.
class AddFavoriteSheet extends StatefulWidget {
  const AddFavoriteSheet({super.key});

  static Future<(String, String)?> show(BuildContext context) {
    return showModalBottomSheet<(String, String)>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const AddFavoriteSheet(),
    );
  }

  @override
  State<AddFavoriteSheet> createState() => _AddFavoriteSheetState();
}

class _AddFavoriteSheetState extends State<AddFavoriteSheet> {
  String _base = 'USD';
  String _quote = 'IDR';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsProvider>();
    final baseModel = settings.currencyByCode(_base);
    final quoteModel = settings.currencyByCode(_quote);
    final isSame = _base == _quote;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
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
          Text('Add Favorite Pair', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Track your frequently used currency pairs and view their latest reference rates.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _SelectorBox(
                  label: 'Base Currency',
                  code: baseModel.code,
                  name: baseModel.name,
                  type: baseModel.type,
                  onTap: () async {
                    final picked = await CurrencyPickerSheet.show(
                      context,
                      selectedCode: _base,
                      title: 'Select Base Currency',
                    );
                    if (picked != null) {
                      setState(() => _base = picked);
                    }
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: IconButton.filledTonal(
                  onPressed: () {
                    setState(() {
                      final temp = _base;
                      _base = _quote;
                      _quote = temp;
                    });
                  },
                  icon: const Icon(Icons.swap_horiz_rounded),
                ),
              ),
              Expanded(
                child: _SelectorBox(
                  label: 'Target Currency',
                  code: quoteModel.code,
                  name: quoteModel.name,
                  type: quoteModel.type,
                  onTap: () async {
                    final picked = await CurrencyPickerSheet.show(
                      context,
                      selectedCode: _quote,
                      title: 'Select Target Currency',
                    );
                    if (picked != null) {
                      setState(() => _quote = picked);
                    }
                  },
                ),
              ),
            ],
          ),
          if (isSame) ...[
            const SizedBox(height: 10),
            Text(
              'Choose two different currencies to form a pair.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: isSame
                ? null
                : () => Navigator.of(context).pop((_base, _quote)),
            icon: const Icon(Icons.star_rounded),
            label: Text('Save $_base / $_quote'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectorBox extends StatelessWidget {
  const _SelectorBox({
    required this.label,
    required this.code,
    required this.name,
    required this.type,
    required this.onTap,
  });

  final String label;
  final String code;
  final String name;
  final String type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
            const SizedBox(height: 8),
            Row(
              children: [
                CurrencyBadge(code: code, type: type, size: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        code,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                      ),
                    ],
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
