import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/media_shelf_watcher.dart';
import '../../providers/app_providers.dart';

/// A slim line above the navigation bar while the shelf on screen is not
/// confirmed by the server. Hidden when everything is synced.
///
/// It never claims "saved" for changes the server has not confirmed: those
/// count as pending until Firestore reports them written.
class SyncStatusBanner extends ConsumerWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(shelfSyncStatusProvider);
    final content = syncBannerContent(status);
    if (content == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final isError = status == ShelfSyncStatus.error;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: isError ? colors.errorContainer : colors.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(
                content.icon,
                size: 18,
                color: isError
                    ? colors.onErrorContainer
                    : colors.onSecondaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  content.message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: isError
                        ? colors.onErrorContainer
                        : colors.onSecondaryContainer,
                  ),
                ),
              ),
              if (isError)
                TextButton(
                  onPressed: () => ref.invalidate(shelfSnapshotsProvider),
                  child: const Text('Retry'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon and text for [status], or null when nothing should be shown.
({IconData icon, String message})? syncBannerContent(ShelfSyncStatus status) =>
    switch (status) {
      ShelfSyncStatus.pending => (
        icon: Icons.cloud_upload_outlined,
        message:
            'Saving changes… They are kept on this device and upload when '
            'you are online.',
      ),
      ShelfSyncStatus.offline => (
        icon: Icons.cloud_off_outlined,
        message: 'Offline — showing your shelf saved on this device.',
      ),
      ShelfSyncStatus.error => (
        icon: Icons.sync_problem_rounded,
        message: 'Your shelf could not sync with the server.',
      ),
      ShelfSyncStatus.synced || ShelfSyncStatus.unknown => null,
    };
