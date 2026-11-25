import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/daily_reminder_service.dart';
import 'package:my_shelf/data/local_notifications.dart';
import 'package:my_shelf/data/push_notification_service.dart';
import 'package:my_shelf/providers/app_providers.dart';

/// Records what the app asks of flutter_local_notifications.
class _FakePlugin implements FlutterLocalNotificationsPlugin {
  int initializeCalls = 0;
  DidReceiveNotificationResponseCallback? onTap;
  final List<int> cancelled = [];
  NotificationAppLaunchDetails? launchDetails;

  @override
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    initializeCalls++;
    // Like the real plugin: the latest call owns the tap callback.
    onTap = onDidReceiveNotificationResponse;
    return true;
  }

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async => launchDetails;

  @override
  Future<void> cancel(int id, {String? tag}) async => cancelled.add(id);

  /// What the OS does when the user taps a notification with [payload].
  void tap(String? payload) => onTap?.call(
    NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      payload: payload,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakePlugin plugin;
  late LocalNotifications local;

  setUp(() {
    plugin = _FakePlugin();
    local = LocalNotifications(plugin: plugin);
  });

  group('LocalNotifications', () {
    test('initializes the plugin only once', () async {
      await Future.wait([
        local.ensureInitialized(),
        local.ensureInitialized(),
        local.ensureInitialized(),
      ]);
      expect(plugin.initializeCalls, 1);
    });

    test('publishes taps with their payload', () async {
      await local.ensureInitialized();
      final taps = <String?>[];
      local.taps.listen(taps.add);
      plugin.tap('/home');
      plugin.tap('/entry/abc');
      await pumpEventQueue();
      expect(taps, ['/home', '/entry/abc']);
    });

    test('the launch payload is handed out once', () async {
      plugin.launchDetails = NotificationAppLaunchDetails(
        true,
        notificationResponse: NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: '/entry/abc',
        ),
      );
      await local.ensureInitialized();
      expect(local.takeLaunchPayload(), '/entry/abc');
      expect(local.takeLaunchPayload(), isNull);
    });

    test('no launch payload when the app was opened normally', () async {
      plugin.launchDetails = const NotificationAppLaunchDetails(false);
      await local.ensureInitialized();
      expect(local.takeLaunchPayload(), isNull);
    });
  });

  group('tap routing shared by push and the daily reminder', () {
    test('a foreground push tap still opens its screen after the daily '
        'reminder was configured (the old initialize() conflict)', () async {
      final push = PushNotificationService(local: local);
      final reminder = DailyReminderService(local: local);
      addTearDown(push.dispose);

      await push.startLocalTapRouting();
      // Turning the reminder off/on touches the plugin again; before, its
      // own initialize() call replaced the push tap callback.
      await reminder.cancel();
      expect(plugin.initializeCalls, 1);
      expect(plugin.cancelled, [DailyReminderService.notificationId]);

      plugin.tap('/entry/abc');
      await pumpEventQueue();
      expect(push.pendingRoute.value, '/entry/abc');
    });

    test('a reminder tap opens Home', () async {
      final push = PushNotificationService(local: local);
      addTearDown(push.dispose);
      await push.startLocalTapRouting();
      plugin.tap(DailyReminderService.tapRoute);
      await pumpEventQueue();
      expect(push.pendingRoute.value, '/home');
    });

    test('unknown or external payloads are ignored', () async {
      final push = PushNotificationService(local: local);
      addTearDown(push.dispose);
      await push.startLocalTapRouting();
      for (final payload in [
        'https://evil.example/phish',
        '/entry/new',
        '/admin',
        null,
      ]) {
        plugin.tap(payload);
      }
      await pumpEventQueue();
      expect(push.pendingRoute.value, isNull);
    });

    test('the notification that launched the app is routed', () async {
      plugin.launchDetails = NotificationAppLaunchDetails(
        true,
        notificationResponse: NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: '/user/bob',
        ),
      );
      final push = PushNotificationService(local: local);
      addTearDown(push.dispose);
      await push.startLocalTapRouting();
      expect(push.pendingRoute.value, '/user/bob');
    });

    test('starting tap routing twice does not deliver taps twice', () async {
      final push = PushNotificationService(local: local);
      addTearDown(push.dispose);
      var changes = 0;
      push.pendingRoute.addListener(() => changes++);
      await push.startLocalTapRouting();
      await push.startLocalTapRouting();
      plugin.tap('/home');
      await pumpEventQueue();
      expect(changes, 1);
    });

    test('no routing on platforms without notifications', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final push = PushNotificationService(local: local);
      addTearDown(push.dispose);
      await push.startLocalTapRouting();
      expect(plugin.initializeCalls, 0);
    });
  });

  group('backgroundNotificationContent', () {
    test('notification messages are left to the operating system', () {
      expect(
        backgroundNotificationContent({
          'title': 'Hi',
          'route': '/home',
        }, hasNotification: true),
        isNull,
      );
    });

    test('data-only messages with a title or body are shown', () {
      final content = backgroundNotificationContent({
        'title': 'New follower',
        'body': 'bob follows you',
        'route': '/user/bob',
      }, hasNotification: false);
      expect(content?.title, 'New follower');
      expect(content?.body, 'bob follows you');
      expect(content?.route, '/user/bob');
    });

    test('silent data messages are not shown', () {
      expect(
        backgroundNotificationContent({
          'route': '/home',
        }, hasNotification: false),
        isNull,
      );
      expect(
        backgroundNotificationContent({'title': '  '}, hasNotification: false),
        isNull,
      );
    });

    test('an unsafe route is dropped but the message is still shown', () {
      final content = backgroundNotificationContent({
        'body': 'Update',
        'route': 'https://evil.example',
      }, hasNotification: false);
      expect(content?.body, 'Update');
      expect(content?.route, isNull);
    });
  });

  group('parseReminderTime', () {
    test('reads HH:mm', () {
      expect(parseReminderTime('20:05'), const TimeOfDay(hour: 20, minute: 5));
      expect(parseReminderTime('00:00'), const TimeOfDay(hour: 0, minute: 0));
    });

    test('rejects anything else', () {
      for (final value in [null, '', '8:05', '24:00', '12:60', 'noon']) {
        expect(parseReminderTime(value), isNull, reason: value);
      }
    });
  });
}
