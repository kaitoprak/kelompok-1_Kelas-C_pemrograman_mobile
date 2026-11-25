import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/share_content.dart';
import '../core/widgets/shelf_widgets.dart';
import '../data/push_notification_service.dart';
import '../domain/media_entry.dart';
import '../providers/app_providers.dart';
import 'account/account_widgets.dart';
import 'social/social_widgets.dart';
import '../core/utils/error_messages.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(mediaEntriesProvider);
    final name = ref.watch(profileNameProvider).asData?.value ?? 'Reader';
    final themeMode =
        ref.watch(themeModeProvider).asData?.value ?? ThemeMode.dark;
    final reminderTime = ref.watch(dailyReminderProvider).asData?.value;
    final reminderLoading = ref.watch(dailyReminderProvider).isLoading;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: entries.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => LoadingFailure(
            message: 'Your profile could not be loaded.',
            onRetry: () => ref.read(mediaEntriesProvider.notifier).refresh(),
          ),
          data: (items) {
            final booksRead = items
                .where(
                  (entry) =>
                      entry.type == MediaType.book &&
                      entry.status == MediaStatus.completed,
                )
                .length;
            final moviesWatched = items
                .where(
                  (entry) =>
                      entry.type == MediaType.movie &&
                      entry.status == MediaStatus.completed,
                )
                .length;
            final seriesDone = items
                .where(
                  (entry) =>
                      entry.type == MediaType.series &&
                      entry.status == MediaStatus.completed,
                )
                .length;
            final completed = items
                .where((entry) => entry.status == MediaStatus.completed)
                .length;
            final active = items
                .where(
                  (entry) =>
                      entry.status == MediaStatus.currentlyReading ||
                      entry.status == MediaStatus.watching,
                )
                .length;
            final ratings = items
                .map((entry) => entry.rating)
                .whereType<double>()
                .toList();
            final average = ratings.isEmpty
                ? null
                : ratings.reduce((a, b) => a + b) / ratings.length;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                const EmailVerificationCard(),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 31,
                          backgroundColor: Theme.of(context).colorScheme.primary
                              .withValues(alpha: .18),
                          child: Text(
                            name.isEmpty
                                ? 'R'
                                : name.characters.first.toUpperCase(),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Your reading & watch journal',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _editName(context, ref, name),
                          tooltip: 'Edit name',
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const SectionHeading('Your activity'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    StatCard(
                      label: 'Books read',
                      value: booksRead,
                      icon: Icons.menu_book_rounded,
                      color: ShelfColors.book,
                    ),
                    const SizedBox(width: 10),
                    StatCard(
                      label: 'Watched',
                      value: moviesWatched,
                      icon: Icons.local_movies_rounded,
                      color: ShelfColors.movie,
                    ),
                    const SizedBox(width: 10),
                    StatCard(
                      label: 'Series done',
                      value: seriesDone,
                      icon: Icons.live_tv_rounded,
                      color: ShelfColors.series,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        _ActivityLine(
                          icon: Icons.library_books_outlined,
                          label: 'Items on your shelf',
                          value: '${items.length}',
                        ),
                        const Divider(height: 24),
                        _ActivityLine(
                          icon: Icons.check_circle_outline_rounded,
                          label: 'Completed',
                          value: '$completed',
                        ),
                        const Divider(height: 24),
                        _ActivityLine(
                          icon: Icons.timelapse_rounded,
                          label: 'In progress',
                          value: '$active',
                        ),
                        const Divider(height: 24),
                        _ActivityLine(
                          icon: Icons.star_outline_rounded,
                          label: 'Average rating',
                          value: average == null
                              ? '—'
                              : '${average.toStringAsFixed(1)} / 5',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const SectionHeading('Preferences'),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.palette_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Appearance',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined),
                              label: Text('Dark'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined),
                              label: Text('Light'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: Icon(Icons.settings_brightness_outlined),
                              label: Text('System'),
                            ),
                          ],
                          selected: {themeMode},
                          onSelectionChanged: (selection) => ref
                              .read(themeModeProvider.notifier)
                              .set(selection.first),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const ProfileSocialSection(),
                const SizedBox(height: 28),
                const SectionHeading('Daily reminder'),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: const Text('Reading and watching reminder'),
                    subtitle: Text(
                      reminderTime == null
                          ? 'Off'
                          : 'Every day at $reminderTime',
                    ),
                    trailing: reminderLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Switch(
                            value: reminderTime != null,
                            onChanged: (enabled) => enabled
                                ? _chooseReminderTime(
                                    context,
                                    ref,
                                    reminderTime,
                                  )
                                : _disableReminder(context, ref),
                          ),
                    onTap: reminderLoading
                        ? null
                        : () => _chooseReminderTime(context, ref, reminderTime),
                  ),
                ),
                const SizedBox(height: 28),
                const SectionHeading('Push notifications'),
                const SizedBox(height: 10),
                const _PushNotificationCard(),
                const SizedBox(height: 28),
                const SectionHeading('Your data'),
                const SizedBox(height: 10),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.ios_share_rounded),
                        title: const Text('Export a backup'),
                        subtitle: const Text('Share a JSON copy of your shelf'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _export(context, items),
                      ),
                      const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: const Icon(Icons.share_outlined),
                        title: const Text('Share shelf summary'),
                        subtitle: const Text(
                          'Share item totals, not your data',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _shareSummary(context, items),
                      ),
                      const Divider(height: 1, indent: 56),
                      const ListTile(
                        leading: Icon(Icons.cloud_done_outlined),
                        title: Text('Synced to your account'),
                        subtitle: Text(
                          'Saved in the cloud; changes made offline sync later',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const SectionHeading('About'),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SvgPicture.asset(
                          'assets/tmdb_logo.svg',
                          width: 120,
                          height: 24,
                          semanticsLabel: 'TMDB',
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'This product uses the TMDB API but is not endorsed or certified by TMDB.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: const Icon(Icons.logout_rounded),
                    title: const Text('Sign out'),
                    onTap: () async {
                      try {
                        final uid = ref
                            .read(authStateProvider)
                            .asData
                            ?.value
                            ?.uid;
                        if (uid != null) {
                          await ref
                              .read(pushNotificationServiceProvider)
                              .unregister(uid);
                        }
                        // The daily reminder must not fire for the next
                        // account on this device.
                        await ref.read(localSessionCleanerProvider).onSignOut();
                        await ref.read(authRepositoryProvider).signOut();
                      } catch (error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Could not sign out: ${friendlyErrorMessage(error)}',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const DeleteAccountTile(),
                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'MyShelf · Your stories, your pace',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static Future<void> _editName(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && context.mounted) {
      await ref.read(profileNameProvider.notifier).setName(name);
    }
  }

  static Future<void> _export(
    BuildContext context,
    List<MediaEntry> items,
  ) async {
    try {
      final now = DateTime.now();
      final filename =
          'myshelf-backup-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.json';
      final content = const JsonEncoder.withIndent('  ').convert({
        'app': 'MyShelf',
        'version': 1,
        'exportedAt': now.toIso8601String(),
        'entries': items.map((entry) => entry.toMap()).toList(),
      });
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(content),
              mimeType: 'application/json',
              name: filename,
            ),
          ],
          subject: 'MyShelf backup',
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup could not be created: ${friendlyErrorMessage(error)}',
            ),
          ),
        );
      }
    }
  }

  static Future<void> _shareSummary(
    BuildContext context,
    List<MediaEntry> items,
  ) async {
    try {
      await SharePlus.instance.share(
        ShareParams(text: shelfSummaryShareText(items)),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not share shelf summary: ${friendlyErrorMessage(error)}',
            ),
          ),
        );
      }
    }
  }

  static Future<void> _chooseReminderTime(
    BuildContext context,
    WidgetRef ref,
    String? current,
  ) async {
    final parts = current?.split(':');
    final initialTime = parts == null
        ? const TimeOfDay(hour: 20, minute: 0)
        : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    final selected = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (selected == null || !context.mounted) return;
    try {
      await ref.read(dailyReminderProvider.notifier).set(selected);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not schedule reminder: ${friendlyErrorMessage(error)}',
            ),
          ),
        );
      }
    }
  }

  static Future<void> _disableReminder(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      await ref.read(dailyReminderProvider.notifier).disable();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not disable reminder: ${friendlyErrorMessage(error)}',
            ),
          ),
        );
      }
    }
  }
}

class _PushNotificationCard extends ConsumerWidget {
  const _PushNotificationCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registration = ref.watch(pushRegistrationProvider);
    final token = registration.asData?.value.token;
    final (icon, subtitle) = switch (registration) {
      AsyncLoading() => (Icons.notifications_outlined, 'Setting up…'),
      AsyncData(:final value) => switch (value.status) {
        PushStatus.enabled => (
          Icons.notifications_active_outlined,
          'On — you will receive announcements and updates',
        ),
        PushStatus.denied => (
          Icons.notifications_off_outlined,
          'Blocked — allow notifications for MyShelf in system settings, '
              'then tap to retry',
        ),
        PushStatus.unsupported => (
          Icons.notifications_off_outlined,
          'Available in the Android and iOS apps',
        ),
        PushStatus.unavailable => (
          Icons.cloud_off_outlined,
          'Could not connect to Firebase Messaging — tap to retry',
        ),
      },
      AsyncError() => (
        Icons.cloud_off_outlined,
        'Could not connect to Firebase Messaging — tap to retry',
      ),
    };
    final canRetry = switch (registration.asData?.value.status) {
      PushStatus.denied || PushStatus.unavailable => true,
      _ => registration.hasError,
    };
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: const Text('Announcements and updates'),
        subtitle: Text(subtitle),
        trailing: registration.isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : token == null
            ? null
            : IconButton(
                tooltip: 'Copy device token',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: token));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Device token copied. Paste it in Firebase Console '
                          '→ Messaging → Send test message.',
                        ),
                      ),
                    );
                  }
                },
              ),
        onTap: canRetry && !registration.isLoading
            ? () => ref.invalidate(pushRegistrationProvider)
            : null,
      ),
    );
  }
}

class _ActivityLine extends StatelessWidget {
  const _ActivityLine({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        icon,
        size: 19,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 11),
      Expanded(
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
      Text(
        value,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    ],
  );
}
