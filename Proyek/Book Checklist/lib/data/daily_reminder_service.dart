import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class DailyReminderService {
  DailyReminderService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _notificationId = 1;
  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initialization;

  Future<void> schedule(TimeOfDay time) async {
    _ensureMobile();
    await _ensureInitialized();
    final granted = await _requestPermission();
    if (!granted) throw StateError('Notification permission was not granted.');

    await _plugin.zonedSchedule(
      _notificationId,
      'A little time for your shelf?',
      'Pick up a book, movie, or series you love.',
      nextOccurrence(tz.TZDateTime.now(tz.local), time),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'myshelf_high_importance',
          'MyShelf notifications',
          channelDescription:
              'Push alerts, new followers, and pop-up reminders.',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @visibleForTesting
  static tz.TZDateTime nextOccurrence(tz.TZDateTime now, TimeOfDay time) {
    var scheduled = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  Future<void> cancel() async {
    _ensureMobile();
    await _ensureInitialized();
    await _plugin.cancel(_notificationId);
  }

  Future<void> _ensureInitialized() async {
    final future = _initialization ??= _initialize();
    try {
      await future;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initialize() async {
    tz_data.initializeTimeZones();
    final timezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezone.identifier));
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    return await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  void _ensureMobile() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      throw UnsupportedError(
        'Daily reminders are supported on Android and iOS.',
      );
    }
  }
}
