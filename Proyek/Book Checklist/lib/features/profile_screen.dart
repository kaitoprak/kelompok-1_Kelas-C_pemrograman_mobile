import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/error_messages.dart';
import '../core/utils/share_content.dart';
import '../core/utils/shelf_backup.dart';
import '../core/widgets/glass_widgets.dart';
import '../core/widgets/shelf_widgets.dart';
import '../domain/media_entry.dart';
import '../providers/app_providers.dart';
import '../providers/notification_providers.dart';
import '../providers/social_providers.dart';
import 'social/social_widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(mediaEntriesProvider);
    final name = ref.watch(profileNameProvider).asData?.value ?? 'Reader';
    final email = ref.watch(authStateProvider).asData?.value?.email?.trim();
    final publicProfile = ref.watch(myProfileProvider).asData?.value;
    final identitySubtitle = [
      if (publicProfile != null) publicProfile.handle,
      if (email != null && email.isNotEmpty) email,
    ].join(' · ');
    final themeMode =
        ref.watch(themeModeProvider).asData?.value ?? ThemeMode.dark;
    final reminderTime = ref.watch(dailyReminderProvider).asData?.value;
    final reminderLoading = ref.watch(dailyReminderProvider).isLoading;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GlassAppBar(title: Text('Profile')),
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
                GlassContainer(
                  enableBlur: true,
                  blur: 18,
                  padding: const EdgeInsets.all(20),
                  glowColor: ShelfColors.primaryBlue,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              ShelfColors.primaryBlue,
                              ShelfColors.secondaryViolet,
                            ],
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 29,
                          backgroundColor: Theme.of(context).colorScheme.surface,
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
                              identitySubtitle.isEmpty
                                  ? 'Your reading & watch journal'
                                  : identitySubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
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
                const SizedBox(height: 24),
                const SectionHeading('Your activity'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    StatCard(
                      label: 'Books read',
                      value: booksRead,
                      icon: Icons.menu_book_rounded,
                      color: ShelfColors.mediaAccent(
                        MediaType.book,
                        Theme.of(context).brightness,
                      ),
                      onTap: () => context.go('/books'),
                    ),
                    const SizedBox(width: 10),
                    StatCard(
                      label: 'Watched',
                      value: moviesWatched,
                      icon: Icons.local_movies_rounded,
                      color: ShelfColors.mediaAccent(
                        MediaType.movie,
                        Theme.of(context).brightness,
                      ),
                      onTap: () => context.go('/movies'),
                    ),
                    const SizedBox(width: 10),
                    StatCard(
                      label: 'Series done',
                      value: seriesDone,
                      icon: Icons.live_tv_rounded,
                      color: ShelfColors.mediaAccent(
                        MediaType.series,
                        Theme.of(context).brightness,
                      ),
                      onTap: () => context.go('/series'),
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
                        leading: const Icon(Icons.download_rounded),
                        title: const Text('Import a backup'),
                        subtitle: const Text(
                          'Restore items from a JSON backup',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _importBackup(context, ref, items),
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
                        Row(
                          children: [
                            Text(
                              'MyShelf',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const Spacer(),
                            Text(
                              'v1.0.0',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SvgPicture.asset(
                          'assets/tmdb_logo.svg',
                          width: 120,
                          height: 24,
                          semanticsLabel: 'TMDB',
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'This product uses the TMDB API but is not endorsed or certified by TMDB. Book metadata is provided by Open Library and series metadata by TVmaze.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.logout_rounded),
                        title: const Text('Sign out'),
                        onTap: () => _confirmSignOut(context, ref),
                      ),
                      const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: Icon(
                          Icons.delete_forever_outlined,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: Text(
                          'Delete account',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        subtitle: const Text(
                          'Permanently remove your shelf and account',
                        ),
                        onTap: () => _confirmDeleteAccount(context, ref),
                      ),
                    ],
                  ),
                ),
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

  static Future<void> _confirmSignOut(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You can sign back in anytime to access your synced shelf.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      final uid = ref.read(authStateProvider).asData?.value?.uid;
      if (uid != null) {
        try {
          await ref
              .read(pushNotificationServiceProvider)
              .removeDeviceToken(
                uid: uid,
                firestore: ref.read(firebaseFirestoreProvider),
              );
        } catch (_) {
          // Best-effort token cleanup before signing out.
        }
      }
      await ref.read(authRepositoryProvider).signOut();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(error, action: 'Could not sign out'),
            ),
          ),
        );
      }
    }
  }

  static Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This permanently deletes your account and all items on your shelf. '
          'Export a backup first if you want to keep a copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      await ref.read(mediaRepositoryProvider).deleteAllForCurrentUser();
      await ref.read(authRepositoryProvider).deleteAccount();
    } on FirebaseAuthException catch (error) {
      if (!context.mounted) return;
      final message = error.code == 'requires-recent-login'
          ? 'For security, please sign out and sign back in before deleting your account.'
          : friendlyErrorMessage(error, action: 'Could not delete account');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(error, action: 'Could not delete account'),
            ),
          ),
        );
      }
    }
  }

  static Future<void> _importBackup(
    BuildContext context,
    WidgetRef ref,
    List<MediaEntry> existing,
  ) async {
    final controller = TextEditingController();
    String? errorText;
    final plan = await showDialog<BackupImportPlan>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Import a backup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Paste the contents of an exported MyShelf JSON backup file. '
                  'Items already on your shelf will be skipped.',
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final data = await Clipboard.getData(
                        Clipboard.kTextPlain,
                      );
                      if (data?.text != null) {
                        controller.text = data!.text!;
                        setDialogState(() => errorText = null);
                      }
                    },
                    icon: const Icon(Icons.content_paste_rounded, size: 18),
                    label: const Text('Paste from clipboard'),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: controller,
                  maxLines: 6,
                  decoration: InputDecoration(
                    labelText: 'Backup JSON',
                    hintText: '{ "app": "MyShelf", "entries": [ ... ] }',
                    alignLabelWithHint: true,
                    errorText: errorText,
                  ),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  final parsed = parseShelfBackupJson(
                    controller.text,
                    existing: existing,
                  );
                  Navigator.pop(dialogContext, parsed);
                } on FormatException catch (error) {
                  setDialogState(() => errorText = error.message);
                } catch (_) {
                  setDialogState(
                    () => errorText = 'Could not read this JSON backup.',
                  );
                }
              },
              child: const Text('Import'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (plan == null || !context.mounted) return;

    if (plan.entriesToImport.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            plan.duplicateCount > 0
                ? 'All ${plan.duplicateCount} items are already on your shelf.'
                : 'No items to import.',
          ),
        ),
      );
      return;
    }

    var imported = 0;
    try {
      final notifier = ref.read(mediaEntriesProvider.notifier);
      for (final entry in plan.entriesToImport) {
        await notifier.save(entry);
        imported++;
      }
      if (!context.mounted) return;
      final skippedNote = plan.duplicateCount > 0
          ? ' (${plan.duplicateCount} duplicates skipped)'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Imported $imported ${imported == 1 ? 'item' : 'items'}$skippedNote.',
          ),
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(
                error,
                action: imported > 0
                    ? 'Imported $imported items before stopping'
                    : 'Could not import backup',
              ),
            ),
          ),
        );
      }
    }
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
      final publicProfile = ref.read(myProfileProvider).asData?.value;
      if (publicProfile != null) {
        try {
          await ref
              .read(socialRepositoryProvider)
              .saveProfile(
                username: publicProfile.username,
                displayName: name,
              );
          ref
            ..invalidate(myProfileProvider)
            ..invalidate(userProfileProvider(publicProfile.uid));
        } catch (_) {
          // Best-effort sync; local/auth display name was already saved.
        }
      }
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
              friendlyErrorMessage(error, action: 'Backup could not be created'),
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
              friendlyErrorMessage(
                error,
                action: 'Could not share shelf summary',
              ),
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
              friendlyErrorMessage(
                error,
                action: 'Could not schedule reminder',
              ),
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
              friendlyErrorMessage(
                error,
                action: 'Could not disable reminder',
              ),
            ),
          ),
        );
      }
    }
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
