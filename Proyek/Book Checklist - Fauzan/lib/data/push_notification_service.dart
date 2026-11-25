import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'local_notifications.dart';

enum PushStatus {
  /// Web and desktop builds do not receive push notifications.
  unsupported,

  /// The user declined the notification permission.
  denied,

  /// Registered: the device token is stored and the app listens for messages.
  enabled,

  /// Firebase Messaging could not be reached (offline, no Google Play
  /// services, misconfigured project...).
  unavailable,
}

class PushRegistration {
  const PushRegistration(this.status, {this.token, this.error});

  final PushStatus status;
  final String? token;
  final Object? error;
}

/// Receives Firebase Cloud Messaging (FCM) push notifications.
///
/// * The device token is saved at `users/{uid}/devices/{token}` so a server
///   (or the Firebase Console) can target this user's devices.
/// * Every device is subscribed to the [broadcastTopic] topic, so a message
///   sent from the Firebase Console to that topic reaches all users.
/// * A message may carry a `route` data field (for example `/entry/<id>` or
///   `/user/<uid>`); tapping the notification opens that screen.
// The classic FCM registration token (getToken / onTokenRefresh /
// deleteToken) is deprecated in favour of the newer FID-based register() API,
// but it is still what the Firebase Console's "Send test message" and the
// FCM HTTP v1 API accept, so this service keeps using it.
// ignore_for_file: deprecated_member_use

class PushNotificationService {
  PushNotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
    FlutterLocalNotificationsPlugin? localNotifications,
    LocalNotifications? local,
  }) : _messagingOverride = messaging,
       _firestoreOverride = firestore,
       _local = local ?? LocalNotifications(plugin: localNotifications);

  static const channelId = 'push_notifications';
  static const channelName = 'Push notifications';
  static const broadcastTopic = 'all';

  final FirebaseMessaging? _messagingOverride;
  final FirebaseFirestore? _firestoreOverride;
  final LocalNotifications _local;
  StreamSubscription<String?>? _localTaps;

  // Resolved lazily so constructing the service never touches Firebase.
  FirebaseMessaging get _messaging =>
      _messagingOverride ?? FirebaseMessaging.instance;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  /// The screen a tapped notification asked to open. The app consumes it and
  /// resets it to null.
  final ValueNotifier<String?> pendingRoute = ValueNotifier(null);

  final List<StreamSubscription<Object?>> _subscriptions = [];
  String? _registeredUid;
  var _notificationId = 1000;

  static bool get isSupported => LocalNotifications.isSupported;

  /// Routes taps on local notifications (push messages shown while the app
  /// was open, and the daily reminder) to [pendingRoute], including the tap
  /// that launched the app. Independent of push registration, so it works
  /// even when push is denied. Safe to call repeatedly.
  Future<void> startLocalTapRouting() async {
    if (!isSupported || _localTaps != null) return;
    _localTaps = _local.taps.listen(
      (payload) => _openRoute(routeFor({'route': payload})),
    );
    try {
      await _local.ensureInitialized();
      final launch = _local.takeLaunchPayload();
      if (launch != null) _openRoute(routeFor({'route': launch}));
    } catch (error) {
      debugPrint('Local notifications unavailable: $error');
    }
  }

  /// Asks for permission, stores the device token for [uid] and starts
  /// listening for messages. Never throws: failures are reported in the
  /// returned [PushRegistration].
  Future<PushRegistration> register(String uid) async {
    if (!isSupported) return const PushRegistration(PushStatus.unsupported);
    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return const PushRegistration(PushStatus.denied);
      }

      await _initializeLocalNotifications();
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      await _cancelSubscriptions();
      _registeredUid = uid;
      _subscriptions
        ..add(FirebaseMessaging.onMessage.listen(_showForegroundMessage))
        ..add(
          FirebaseMessaging.onMessageOpenedApp.listen(
            (message) => _openRoute(routeFor(message.data)),
          ),
        )
        ..add(
          _messaging.onTokenRefresh.listen(
            (token) => _saveToken(uid, token).catchError(
              (Object error) => debugPrint('Push token refresh failed: $error'),
            ),
          ),
        );

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) _openRoute(routeFor(initialMessage.data));

      final token = await _messaging.getToken();
      if (token == null) {
        return const PushRegistration(PushStatus.unavailable);
      }
      await _saveToken(uid, token);
      await _messaging.subscribeToTopic(broadcastTopic);
      return PushRegistration(PushStatus.enabled, token: token);
    } catch (error) {
      debugPrint('Push notifications unavailable: $error');
      return PushRegistration(PushStatus.unavailable, error: error);
    }
  }

  /// Stops this device from receiving pushes for [uid]. Call before signing
  /// out so the next account on the device does not get them.
  Future<void> unregister(String uid) async {
    if (!isSupported) return;
    await _cancelSubscriptions();
    _registeredUid = null;
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _firestore.doc('users/$uid/devices/$token').delete();
      }
      await _messaging.unsubscribeFromTopic(broadcastTopic);
      await _messaging.deleteToken();
    } catch (error) {
      debugPrint('Could not unregister push notifications: $error');
    }
  }

  /// Returns the in-app route a message asks to open, or null. Only routes
  /// the app knows are accepted, so a message cannot send the user anywhere
  /// unexpected.
  @visibleForTesting
  static String? routeFor(Map<String, dynamic> data) {
    final route = data['route'];
    if (route is! String) return null;
    final uri = Uri.tryParse(route.trim());
    if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
    final segments = uri.pathSegments;
    if (segments.any((segment) => segment.isEmpty)) return null;
    final allowed = switch (segments) {
      ['home' || 'books' || 'movies' || 'series' || 'profile' || 'search'] =>
        true,
      ['entry', final id] => id != 'new',
      ['user', _] => true,
      ['user', _, 'followers' || 'following'] => true,
      _ => false,
    };
    return allowed ? '/${segments.join('/')}' : null;
  }

  Future<void> _saveToken(String uid, String token) {
    if (_registeredUid != uid) return Future.value();
    return _firestore.doc('users/$uid/devices/$token').set({
      'token': token,
      'platform': defaultTargetPlatform.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _initializeLocalNotifications() async {
    // Initialized once for the whole app (LocalNotifications); taps reach
    // us through startLocalTapRouting(), whatever initialized it first.
    await _local.ensureInitialized();
    await createPushChannel(_local.plugin);
  }

  /// The Android channel pushes are shown on (also referenced in
  /// AndroidManifest.xml as the FCM default channel).
  static Future<void> createPushChannel(
    FlutterLocalNotificationsPlugin plugin,
  ) async {
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: 'Announcements and updates from MyShelf.',
            importance: Importance.high,
          ),
        );
  }

  static const pushDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'Announcements and updates from MyShelf.',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  /// Android does not display FCM notifications while the app is open, so
  /// show them as local notifications. iOS shows them itself (see
  /// setForegroundNotificationPresentationOptions).
  Future<void> _showForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _local.plugin.show(
        _notificationId++,
        notification.title,
        notification.body,
        pushDetails,
        payload: routeFor(message.data),
      );
    } catch (error) {
      debugPrint('Could not show push notification: $error');
    }
  }

  void _openRoute(String? route) {
    if (route != null) pendingRoute.value = route;
  }

  Future<void> _cancelSubscriptions() async {
    final subscriptions = List.of(_subscriptions);
    _subscriptions.clear();
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  Future<void> dispose() async {
    await _cancelSubscriptions();
    await _localTaps?.cancel();
    _localTaps = null;
    pendingRoute.dispose();
  }
}

/// Title, body and route for a message received while the app is in the
/// background or terminated, or null when nothing should be shown.
///
/// Messages with a `notification` block are displayed by Android/iOS
/// themselves (and opened through onMessageOpenedApp / getInitialMessage).
/// Data-only messages are shown only when they carry a `title` or `body`
/// data field; the route is validated like any other.
@visibleForTesting
({String? title, String? body, String? route})? backgroundNotificationContent(
  Map<String, dynamic> data, {
  required bool hasNotification,
}) {
  if (hasNotification) return null;
  final title = data['title'];
  final body = data['body'];
  final hasTitle = title is String && title.trim().isNotEmpty;
  final hasBody = body is String && body.trim().isNotEmpty;
  if (!hasTitle && !hasBody) return null;
  return (
    title: hasTitle ? title : null,
    body: hasBody ? body : null,
    route: PushNotificationService.routeFor(data),
  );
}

/// FCM handler for messages that arrive while the app is in the background
/// or terminated. Runs in a separate isolate: keep it small and do not use
/// app state. Registered in main.dart.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  final content = backgroundNotificationContent(
    message.data,
    hasNotification: message.notification != null,
  );
  if (content == null) return;
  try {
    final local = LocalNotifications();
    await local.ensureInitialized();
    await PushNotificationService.createPushChannel(local.plugin);
    await local.plugin.show(
      // Stable per message, so a redelivered message replaces itself.
      (message.messageId ?? '${content.title}${content.body}').hashCode &
          0x7fffffff,
      content.title,
      content.body,
      PushNotificationService.pushDetails,
      payload: content.route,
    );
  } catch (error) {
    debugPrint('Background notification could not be shown: $error');
  }
}
