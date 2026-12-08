import 'package:material_ui/material_ui.dart';
import '../../core/constants/currency_metadata.dart';

/// Displays a currency flag or recognizable indicator inside a polished badge.
class CurrencyBadge extends StatelessWidget {
  const CurrencyBadge({
    super.key,
    required this.code,
    this.type = 'currency',
    this.size = 42,
  });

  final String code;
  final String type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flag = CurrencyMetadata.flagFor(code, type: type);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: Text(
        flag,
        style: TextStyle(fontSize: size * 0.5),
      ),
    );
  }
}
