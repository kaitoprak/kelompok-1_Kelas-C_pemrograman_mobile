import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// The one owner of `flutter_local_notifications` in the app.
///
/// The plugin is a process-wide singleton and only the latest
/// `initialize()` call receives notification taps. Push notifications and
/// the daily reminder used to initialize it separately, so whichever ran
/// last silently disabled the other's tap handling. Everything now goes
/// through this class: it initializes the plugin once and publishes every
/// tap (with its payload) on [taps].
///
/// Payload convention: an in-app route such as `/home` or `/entry/<id>`;
/// the receiver validates it (see PushNotificationService.routeFor).
class LocalNotifications {
  LocalNotifications({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<String?>.broadcast();
  Future<void>? _initialization;
  String? _launchPayload;
  var _launchPayloadTaken = false;

  /// The plugin, for showing, scheduling and cancelling. Call
  /// [ensureInitialized] first.
  FlutterLocalNotificationsPlugin get plugin => _plugin;

  /// Payloads of notifications the user tapped while the app was running.
  Stream<String?> get taps => _taps.stream;

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Initializes the plugin exactly once, however often it is called.
  Future<void> ensureInitialized() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permissions are requested where they are needed (push
        // registration, enabling the reminder), never at start-up.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _taps.add(response.payload),
    );
    // A local notification tapped while the app was not running.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _launchPayload = launch?.notificationResponse?.payload;
    }
  }

  /// The payload of the notification that launched the app, once; null
  /// afterwards or when the app was opened normally.
  String? takeLaunchPayload() {
    if (_launchPayloadTaken) return null;
    _launchPayloadTaken = true;
    return _launchPayload;
  }

  Future<void> dispose() => _taps.close();
}
