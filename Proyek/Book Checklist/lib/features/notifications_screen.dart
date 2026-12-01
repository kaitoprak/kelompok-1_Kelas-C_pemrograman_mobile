import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/glass_widgets.dart';
import '../domain/app_notification.dart';
import '../providers/notification_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    final items = notifications.asData?.value ?? const <AppNotification>[];

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: GlassAppBar(
          title: const Text('Notifications'),
          actions: [
            if (unreadCount > 0)
              IconButton(
                tooltip: 'Mark all as read',
                onPressed: () =>
                    ref.read(notificationsProvider.notifier).markAllRead(),
                icon: const Icon(Icons.done_all_rounded),
              ),
            PopupMenuButton<_NotificationMenuAction>(
              tooltip: 'More options',
              onSelected: (action) => _handleMenuAction(context, ref, action),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _NotificationMenuAction.sendTest,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.notifications_active_outlined),
                    title: Text('Send test pop-up'),
                  ),
                ),
                const PopupMenuItem(
                  value: _NotificationMenuAction.copyToken,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.key_rounded),
                    title: Text('Copy FCM device token'),
                  ),
                ),
                if (items.isNotEmpty)
                  const PopupMenuItem(
                    value: _NotificationMenuAction.clearAll,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_sweep_outlined),
                      title: Text('Clear all'),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: notifications.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load notifications.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
            data: (list) {
              if (list.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: .12),
                            ),
                            child: Icon(
                              Icons.notifications_none_rounded,
                              size: 32,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No notifications yet',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Push alerts, new followers, and reminders will show up here.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.tonalIcon(
                            onPressed: () => ref
                                .read(notificationsProvider.notifier)
                                .sendTestNotification(),
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            label: const Text('Send test pop-up'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                itemCount: list.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = list[index];
                  return _NotificationTile(
                    item: item,
                    onTap: () async {
                      await ref
                          .read(notificationsProvider.notifier)
                          .markRead(item.id);
                      if (!context.mounted) return;
                      final route = item.route;
                      if (route != null &&
                          route.isNotEmpty &&
                          route != '/notifications') {
                        context.push(route);
                      }
                    },
                    onDismissed: () => ref
                        .read(notificationsProvider.notifier)
                        .remove(item.id),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    _NotificationMenuAction action,
  ) async {
    switch (action) {
      case _NotificationMenuAction.sendTest:
        await ref.read(notificationsProvider.notifier).sendTestNotification();
      case _NotificationMenuAction.copyToken:
        final token = await ref
            .read(pushNotificationServiceProvider)
            .getFcmToken();
        if (!context.mounted) return;
        if (token == null || token.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('FCM token is unavailable on this device.'),
            ),
          );
          return;
        }
        await Clipboard.setData(ClipboardData(text: token));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('FCM device token copied to clipboard.')),
        );
      case _NotificationMenuAction.clearAll:
        await ref.read(notificationsProvider.notifier).clearAll();
    }
  }
}

enum _NotificationMenuAction { sendTest, copyToken, clearAll }

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.onTap,
    required this.onDismissed,
  });

  final AppNotification item;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (icon, accent) = switch (item.kind) {
      NotificationKind.push => (
        Icons.campaign_rounded,
        ShelfColors.primaryBlue,
      ),
      NotificationKind.follower => (
        Icons.person_add_alt_1_rounded,
        ShelfColors.secondaryViolet,
      ),
      NotificationKind.reminder => (
        Icons.alarm_rounded,
        ShelfColors.accentCyan,
      ),
      NotificationKind.system => (
        Icons.notifications_active_rounded,
        ShelfColors.primaryBlue,
      ),
    };

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(Icons.delete_outline_rounded, color: colors.error),
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    fontWeight: item.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w800,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _relativeTime(item.createdAt),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          if (!item.isRead) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (item.body.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.body,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _relativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }
}
