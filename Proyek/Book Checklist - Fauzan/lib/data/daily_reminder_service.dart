import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'local_notifications.dart';

/// The optional daily "time for your shelf" notification.
///
/// There is exactly one reminder (a fixed notification id), so scheduling
/// again replaces it instead of adding a duplicate. The plugin is shared
/// with push notifications through [LocalNotifications]; this service never
/// calls `initialize()` itself.
class DailyReminderService {
  DailyReminderService({
    FlutterLocalNotificationsPlugin? plugin,
    LocalNotifications? local,
  }) : _local = local ?? LocalNotifications(plugin: plugin);

  static const notificationId = 1;

  /// Tapping the reminder opens the Home tab.
  static const tapRoute = '/home';

  final LocalNotifications _local;
  Future<void>? _timeZones;

  /// Schedules the reminder every day at [time].
  ///
  /// With [requestPermission] (the user just picked a time) the system
  /// permission is requested and a refusal throws [StateError]. Without it
  /// (restoring a saved reminder after sign-in) no prompt is shown; if
  /// notifications are off the reminder is still scheduled and simply not
  /// displayed until the user allows them.
  Future<void> schedule(TimeOfDay time, {bool requestPermission = true}) async {
    _ensureMobile();
    await _prepare();
    if (requestPermission) {
      final granted = await _requestPermission();
      if (!granted) {
        throw StateError('Notification permission was not granted.');
      }
    }

    await _local.plugin.zonedSchedule(
      notificationId,
      'A little time for your shelf?',
      'Pick up a book, movie, or series you love.',
      nextOccurrence(tz.TZDateTime.now(tz.local), time),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reading_reminder',
          'Daily reminders',
          channelDescription: 'Optional daily reading and watching reminders.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: tapRoute,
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

  /// Removes the scheduled reminder (sign-out, account deletion, or the
  /// user turning it off). Does nothing on platforms without reminders.
  Future<void> cancel() async {
    if (!LocalNotifications.isSupported) return;
    await _local.ensureInitialized();
    await _local.plugin.cancel(notificationId);
  }

  Future<void> _prepare() async {
    await (_timeZones ??= _initializeTimeZones());
    await _local.ensureInitialized();
  }

  static Future<void> _initializeTimeZones() async {
    tz_data.initializeTimeZones();
    final timezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezone.identifier));
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _local.plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    return await _local.plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  void _ensureMobile() {
    if (!LocalNotifications.isSupported) {
      throw UnsupportedError(
        'Daily reminders are supported on Android and iOS.',
      );
    }
  }
}
