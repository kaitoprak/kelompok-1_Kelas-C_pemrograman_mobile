import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/notification_service.dart';
import '../data/push_relay_service.dart';
import '../domain/app_notification.dart';
import 'app_providers.dart';

abstract interface class NotificationStore {
  Future<List<AppNotification>> load(String uid);
  Future<void> save(String uid, List<AppNotification> items);
  Future<Set<String>?> loadSeenFollowers(String uid);
  Future<void> saveSeenFollowers(String uid, Set<String> followerIds);
}

class SharedPrefsNotificationStore implements NotificationStore {
  static String _inboxKey(String uid) => 'notifications_inbox_$uid';
  static String _followersKey(String uid) => 'seen_followers_$uid';

  @override
  Future<List<AppNotification>> load(String uid) async {
    try {
      final prefs = SharedPreferencesAsync();
      final raw = await prefs.getString(_inboxKey(uid));
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final entry in decoded)
          if (entry is Map)
            AppNotification.fromMap(Map<String, Object?>.from(entry)),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> save(String uid, List<AppNotification> items) async {
    try {
      final prefs = SharedPreferencesAsync();
      final encoded = jsonEncode([for (final item in items) item.toMap()]);
      await prefs.setString(_inboxKey(uid), encoded);
    } catch (_) {
      // Best-effort persistence.
    }
  }

  @override
  Future<Set<String>?> loadSeenFollowers(String uid) async {
    try {
      final prefs = SharedPreferencesAsync();
      final list = await prefs.getStringList(_followersKey(uid));
      return list?.toSet();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSeenFollowers(String uid, Set<String> followerIds) async {
    try {
      final prefs = SharedPreferencesAsync();
      await prefs.setStringList(_followersKey(uid), followerIds.toList());
    } catch (_) {
      // Best-effort persistence.
    }
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((
  ref,
) {
  final service = PushNotificationService();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});

final pushRelayServiceProvider = Provider<PushRelayService>((ref) {
  final service = PushRelayService();
  ref.onDispose(service.dispose);
  return service;
});

final notificationStoreProvider = Provider<NotificationStore>(
  (ref) => SharedPrefsNotificationStore(),
);

final notificationsProvider =
    AsyncNotifierProvider<NotificationsController, List<AppNotification>>(
      NotificationsController.new,
    );

final unreadNotificationCountProvider = Provider<int>((ref) {
  final items = ref.watch(notificationsProvider).asData?.value ?? const [];
  return items.where((item) => !item.isRead).length;
});

class NotificationsController extends AsyncNotifier<List<AppNotification>> {
  static const _maxItems = 50;

  @override
  Future<List<AppNotification>> build() async {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) return const [];
    return ref.read(notificationStoreProvider).load(user.uid);
  }

  Future<void> addNotification(
    AppNotification notification, {
    bool showPopup = false,
  }) async {
    final uid = ref.read(authStateProvider).asData?.value?.uid;
    final current = state.asData?.value ?? const <AppNotification>[];
    if (current.any((item) => item.id == notification.id)) return;

    final updated = [notification, ...current].take(_maxItems).toList();
    state = AsyncData(updated);
    if (uid != null) {
      await ref.read(notificationStoreProvider).save(uid, updated);
    }
    if (showPopup) {
      try {
        await ref
            .read(pushNotificationServiceProvider)
            .showPopupNotification(
              title: notification.title,
              body: notification.body,
              payload: notification.route ?? '/notifications',
            );
      } catch (_) {
        // Ignore popup errors on unsupported platforms/tests.
      }
    }
  }

  Future<void> markRead(String id) async {
    final uid = ref.read(authStateProvider).asData?.value?.uid;
    final current = state.asData?.value ?? const <AppNotification>[];
    var changed = false;
    final updated = [
      for (final item in current)
        if (item.id == id && !item.isRead) ...[
          (() {
            changed = true;
            return item.copyWith(isRead: true);
          })(),
        ] else
          item,
    ];
    if (!changed) return;
    state = AsyncData(updated);
    if (uid != null) {
      await ref.read(notificationStoreProvider).save(uid, updated);
    }
  }

  Future<void> markAllRead() async {
    final uid = ref.read(authStateProvider).asData?.value?.uid;
    final current = state.asData?.value ?? const <AppNotification>[];
    if (current.every((item) => item.isRead)) return;
    final updated = [for (final item in current) item.copyWith(isRead: true)];
    state = AsyncData(updated);
    if (uid != null) {
      await ref.read(notificationStoreProvider).save(uid, updated);
    }
  }

  Future<void> remove(String id) async {
    final uid = ref.read(authStateProvider).asData?.value?.uid;
    final current = state.asData?.value ?? const <AppNotification>[];
    final updated = current.where((item) => item.id != id).toList();
    state = AsyncData(updated);
    if (uid != null) {
      await ref.read(notificationStoreProvider).save(uid, updated);
    }
  }

  Future<void> clearAll() async {
    final uid = ref.read(authStateProvider).asData?.value?.uid;
    state = const AsyncData([]);
    if (uid != null) {
      await ref.read(notificationStoreProvider).save(uid, const []);
    }
  }

  Future<void> sendTestNotification() async {
    final now = DateTime.now();
    await addNotification(
      AppNotification(
        id: 'test_${now.millisecondsSinceEpoch}',
        title: 'MyShelf notification',
        body: 'Pop-up notifications are working inside and outside the app.',
        kind: NotificationKind.system,
        createdAt: now,
        route: '/notifications',
      ),
      showPopup: true,
    );
  }
}
