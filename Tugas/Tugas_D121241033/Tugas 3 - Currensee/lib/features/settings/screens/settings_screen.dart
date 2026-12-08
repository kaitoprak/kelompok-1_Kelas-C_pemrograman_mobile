import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../shared/widgets/currency_badge.dart';
import '../../../shared/widgets/currency_picker_sheet.dart';
import '../../home/providers/converter_provider.dart';
import '../../rates/providers/rates_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/about_dialog_sheet.dart';

/// Settings tab: Preferences, cache management, and API attribution.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmClearCache(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Cached Data?'),
        content: const Text(
          'This removes locally cached exchange rates and currency lists. '
          'Your favorite pairs and preferences will be kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final count = await context.read<SettingsProvider>().clearCachedData();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? 'Cleared $count cached dataset${count == 1 ? '' : 's'}.'
              : 'Cache is already empty.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsProvider>();
    final baseModel = settings.currencyByCode(settings.defaultBaseCurrency);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionLabel(label: 'General Preferences'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: CurrencyBadge(
                            code: baseModel.code,
                            type: baseModel.type,
                            size: 40,
                          ),
                          title: const Text('Default Base Currency'),
                          subtitle: Text('${baseModel.code} • ${baseModel.name}'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () async {
                            final picked = await CurrencyPickerSheet.show(
                              context,
                              selectedCode: settings.defaultBaseCurrency,
                              title: 'Default Base Currency',
                            );
                            if (picked != null && context.mounted) {
                              await settings.updateDefaultBaseCurrency(picked);
                              if (!context.mounted) return;
                              context
                                  .read<ConverterProvider>()
                                  .setSourceCurrency(picked);
                              context
                                  .read<RatesProvider>()
                                  .setBaseCurrency(picked);
                            }
                          },
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Appearance',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: SegmentedButton<ThemeMode>(
                                  segments: const [
                                    ButtonSegment(
                                      value: ThemeMode.light,
                                      icon: Icon(Icons.light_mode_outlined),
                                      label: Text('Light'),
                                    ),
                                    ButtonSegment(
                                      value: ThemeMode.dark,
                                      icon: Icon(Icons.dark_mode_outlined),
                                      label: Text('Dark'),
                                    ),
                                    ButtonSegment(
                                      value: ThemeMode.system,
                                      icon: Icon(Icons.brightness_auto_outlined),
                                      label: Text('System'),
                                    ),
                                  ],
                                  selected: {settings.themeMode},
                                  onSelectionChanged: (selection) {
                                    settings.updateThemeMode(selection.first);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Number Formatting',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Applies to converted amounts and reference rates.',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              RadioGroup<NumberFormatPreference>(
                                groupValue: settings.numberFormat,
                                onChanged: (val) {
                                  if (val != null) {
                                    settings.updateNumberFormat(val);
                                  }
                                },
                                child: Column(
                                  children: NumberFormatPreference.values
                                      .map((pref) {
                                    final selected =
                                        settings.numberFormat == pref;
                                    return RadioListTile<NumberFormatPreference>(
                                      value: pref,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      title: Text(pref.label),
                                      selected: selected,
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(label: 'Storage & Data'),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.cleaning_services_outlined),
                      title: const Text('Clear Cached Data'),
                      subtitle: const Text(
                        'Remove offline rate snapshots and currency cache',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _confirmClearCache(context),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(label: 'About & Attribution'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.info_outline_rounded),
                          title: const Text('About CurrenSee'),
                          subtitle: const Text(
                            'Version ${AppConstants.appVersion} • ${AppConstants.appTagline}',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => AboutCurrenseeSheet.show(context),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.api_rounded,
                                    size: 18,
                                    color: theme.colorScheme.secondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Frankfurter API (v2)',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: theme.colorScheme.onSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppConstants.apiAttribution,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                AppConstants.referenceRateNotice,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              SelectableText(
                                AppConstants.apiDocsUrl,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          letterSpacing: 0.9,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
