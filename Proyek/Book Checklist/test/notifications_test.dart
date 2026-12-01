import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_shelf/data/notification_service.dart';
import 'package:my_shelf/data/push_relay_service.dart';
import 'package:my_shelf/domain/app_notification.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/features/home_screen.dart';
import 'package:my_shelf/features/notifications_screen.dart';
import 'package:my_shelf/providers/app_providers.dart';
import 'package:my_shelf/providers/notification_providers.dart';
import 'package:my_shelf/providers/social_providers.dart';

import '../integration_test/support/fake_social_repository.dart';

class _InMemoryNotificationStore implements NotificationStore {
  final Map<String, List<AppNotification>> inbox = {};
  final Map<String, Set<String>> seenFollowers = {};

  @override
  Future<List<AppNotification>> load(String uid) async =>
      List.unmodifiable(inbox[uid] ?? const []);

  @override
  Future<void> save(String uid, List<AppNotification> items) async {
    inbox[uid] = List.of(items);
  }

  @override
  Future<Set<String>?> loadSeenFollowers(String uid) async =>
      seenFollowers[uid];

  @override
  Future<void> saveSeenFollowers(String uid, Set<String> followerIds) async {
    seenFollowers[uid] = Set.of(followerIds);
  }
}

class _SpyPushService extends PushNotificationService {
  final List<(String, String, String?)> shownPopups = [];

  @override
  Future<void> showPopupNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    shownPopups.add((title, body, payload));
  }
}

class _FixedNotificationsController extends NotificationsController {
  _FixedNotificationsController(this._initial);

  final List<AppNotification> _initial;

  @override
  Future<List<AppNotification>> build() async => _initial;
}

class _EmptyEntriesNotifier extends MediaEntriesController {
  @override
  Future<List<MediaEntry>> build() async => const [];
}

void main() {
  group('AppNotification', () {
    test('serializes and deserializes cleanly', () {
      final original = AppNotification(
        id: 'n1',
        title: 'Ayu followed you',
        body: '@ayu is now following your public shelf.',
        kind: NotificationKind.follower,
        createdAt: DateTime(2026, 12, 1, 10, 30),
        isRead: false,
        route: '/user/ayu',
      );

      final parsed = AppNotification.fromMap(original.toMap());

      expect(parsed.id, original.id);
      expect(parsed.title, original.title);
      expect(parsed.body, original.body);
      expect(parsed.kind, NotificationKind.follower);
      expect(parsed.createdAt, original.createdAt);
      expect(parsed.isRead, isFalse);
      expect(parsed.route, '/user/ayu');
    });
  });

  group('NotificationsController', () {
    test('adds, deduplicates, marks read, and triggers pop-up', () async {
      final store = _InMemoryNotificationStore();
      final push = _SpyPushService();
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          notificationStoreProvider.overrideWithValue(store),
          pushNotificationServiceProvider.overrideWithValue(push),
        ],
      );
      addTearDown(container.dispose);

      await container.read(notificationsProvider.future);
      final notifier = container.read(notificationsProvider.notifier);

      final item = AppNotification(
        id: 'push_1',
        title: 'New feature',
        body: 'Check out your shelf!',
        kind: NotificationKind.push,
        createdAt: DateTime(2026, 12, 1, 9, 0),
      );

      await notifier.addNotification(item, showPopup: true);
      await notifier.addNotification(item, showPopup: true); // Duplicate ignored

      expect(container.read(notificationsProvider).asData?.value.length, 1);
      expect(container.read(unreadNotificationCountProvider), 1);
      expect(push.shownPopups.length, 1);

      await notifier.markRead('push_1');
      expect(container.read(unreadNotificationCountProvider), 0);

      await notifier.sendTestNotification();
      expect(container.read(notificationsProvider).asData?.value.length, 2);
      expect(container.read(unreadNotificationCountProvider), 1);
      expect(push.shownPopups.length, 2);

      await notifier.markAllRead();
      expect(container.read(unreadNotificationCountProvider), 0);

      await notifier.remove('push_1');
      expect(container.read(notificationsProvider).asData?.value.length, 1);

      await notifier.clearAll();
      expect(container.read(notificationsProvider).asData?.value, isEmpty);
    });
  });

  group('Home bell icon and NotificationsScreen', () {
    testWidgets('shows unread badge on Home and opens NotificationsScreen', (
      tester,
    ) async {
      final push = _SpyPushService();
      final initial = [
        AppNotification(
          id: 'f1',
          title: 'Rina followed you',
          body: '@rina is now following your public shelf.',
          kind: NotificationKind.follower,
          createdAt: DateTime.now(),
          isRead: false,
        ),
      ];

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            mediaEntriesProvider.overrideWith(_EmptyEntriesNotifier.new),
            profileNameProvider.overrideWith(
              () => _FixedProfileNameNotifier('Budi'),
            ),
            socialRepositoryProvider.overrideWithValue(FakeSocialRepository()),
            pushNotificationServiceProvider.overrideWithValue(push),
            notificationsProvider.overrideWith(
              () => _FixedNotificationsController(initial),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Bell icon and unread badge "1" are visible on Home.
      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Rina followed you'), findsOneWidget);

      await tester.tap(find.byTooltip('Mark all as read'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Mark all as read'), findsNothing);
    });
  });

  group('PushRelayService', () {
    test('sends POST /api/notify-follow with Bearer token and followeeId', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode({'sent': 1}), 200);
      });
      final service = PushRelayService(
        baseUrl: 'https://myshelf-push.vercel.app/',
        client: client,
        getIdToken: () async => 'test-id-token',
      );
      addTearDown(service.dispose);

      final ok = await service.notifyFollow('user_b');

      expect(ok, isTrue);
      expect(
        captured?.url.toString(),
        'https://myshelf-push.vercel.app/api/notify-follow',
      );
      expect(captured?.headers['Authorization'], 'Bearer test-id-token');
      expect(jsonDecode(captured!.body), {'followeeId': 'user_b'});
    });

    test('no-ops cleanly when PUSH_SERVER_URL is not configured', () async {
      var called = false;
      final client = MockClient((request) async {
        called = true;
        return http.Response('{}', 200);
      });
      final service = PushRelayService(
        baseUrl: '',
        client: client,
        getIdToken: () async => 'test-id-token',
      );
      addTearDown(service.dispose);

      expect(await service.notifyFollow('user_b'), isFalse);
      expect(called, isFalse);
    });
  });
}

class _FixedProfileNameNotifier extends ProfileNameController {
  _FixedProfileNameNotifier(this._name);

  final String _name;

  @override
  Future<String> build() async => _name;
}
