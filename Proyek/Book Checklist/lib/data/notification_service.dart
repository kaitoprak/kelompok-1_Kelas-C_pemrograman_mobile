import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../domain/app_notification.dart';

/// Top-level handler for FCM messages received while the app is in the
/// background or terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Ensure Firebase is initialized if background isolate needs it later.
  if (Firebase.apps.isEmpty) {
    try {
      await Firebase.initializeApp();
    } catch (_) {
      // Ignore on platforms requiring explicit options in background isolate.
    }
  }
}

class PushNotificationService {
  PushNotificationService({FlutterLocalNotificationsPlugin? localPlugin})
    : _localPlugin = localPlugin ?? FlutterLocalNotificationsPlugin();

  static const highImportanceChannelId = 'myshelf_high_importance';
  static const highImportanceChannelName = 'MyShelf notifications';
  static const highImportanceChannelDescription =
      'Push alerts, new followers, and pop-up reminders.';

  static const AndroidNotificationChannel highImportanceChannel =
      AndroidNotificationChannel(
        highImportanceChannelId,
        highImportanceChannelName,
        description: highImportanceChannelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

  final FlutterLocalNotificationsPlugin _localPlugin;
  bool _localInitialized = false;
  bool _fcmInitialized = false;
  int _nextLocalId = 1000;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedAppSub;
  StreamSubscription<String>? _onTokenRefreshSub;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _ensureLocalInitialized({
    void Function(String? payload)? onSelectNotification,
  }) async {
    if (_localInitialized || !_isMobile) return;
    await _localPlugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        onSelectNotification?.call(response.payload);
      },
    );

    if (defaultTargetPlatform == TargetPlatform.android) {
      await _localPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(highImportanceChannel);
    }
    _localInitialized = true;
  }

  /// Displays a heads-up pop-up notification on Android and iOS.
  Future<void> showPopupNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_isMobile) return;
    await _ensureLocalInitialized();
    await _requestLocalPermission();
    final id = _nextLocalId++;
    await _localPlugin.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          highImportanceChannelId,
          highImportanceChannelName,
          channelDescription: highImportanceChannelDescription,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          ticker: 'MyShelf',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: payload,
    );
  }

  Future<bool> _requestLocalPermission() async {
    if (!_isMobile) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _localPlugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          true;
    }
    return await _localPlugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  /// Initializes Firebase Cloud Messaging listeners so push messages appear as
  /// heads-up pop-ups both outside and inside the app, and get recorded in the
  /// in-app notification inbox.
  Future<void> initializePush({
    required void Function(AppNotification notification) onIncoming,
    void Function(String route)? onNavigate,
  }) async {
    if (_fcmInitialized) return;
    if (Firebase.apps.isEmpty) return;

    _fcmInitialized = true;
    await _ensureLocalInitialized(
      onSelectNotification: (payload) {
        if (payload != null && payload.isNotEmpty) {
          onNavigate?.call(payload);
        }
      },
    );

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await _requestLocalPermission();

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        final item = _toAppNotification(message);
        if (item == null) return;
        onIncoming(item);
        // Show a heads-up pop-up while the app is in the foreground.
        unawaited(
          showPopupNotification(
            title: item.title,
            body: item.body,
            payload: item.route ?? '/notifications',
          ),
        );
      });

      _onOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final item = _toAppNotification(message, isRead: true);
        if (item != null) onIncoming(item);
        onNavigate?.call(item?.route ?? '/notifications');
      });

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        final item = _toAppNotification(initial, isRead: true);
        if (item != null) onIncoming(item);
        onNavigate?.call(item?.route ?? '/notifications');
      }
    } catch (_) {
      // Allow the app to keep running cleanly if messaging is unavailable.
      _fcmInitialized = false;
    }
  }

  Future<String?> getFcmToken() async {
    if (Firebase.apps.isEmpty) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Registers the device's FCM token under `users/{uid}.fcmTokens` and keeps
  /// it synced whenever Firebase refreshes the token.
  Future<void> syncDeviceToken({
    required String uid,
    required FirebaseFirestore firestore,
  }) async {
    if (Firebase.apps.isEmpty || !_isMobile) return;
    try {
      final token = await getFcmToken();
      if (token != null && token.isNotEmpty) {
        await firestore.collection('users').doc(uid).set({
          'fcmTokens': FieldValue.arrayUnion([token]),
        }, SetOptions(merge: true));
      }
      await _onTokenRefreshSub?.cancel();
      _onTokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((
        newToken,
      ) {
        if (newToken.isEmpty) return;
        unawaited(
          firestore
              .collection('users')
              .doc(uid)
              .set({
                'fcmTokens': FieldValue.arrayUnion([newToken]),
              }, SetOptions(merge: true))
              .catchError((_) {}),
        );
      });
    } catch (_) {
      // Best-effort token registration.
    }
  }

  /// Removes this device's FCM token from `users/{uid}.fcmTokens` on sign-out.
  Future<void> removeDeviceToken({
    required String uid,
    required FirebaseFirestore firestore,
  }) async {
    if (Firebase.apps.isEmpty || !_isMobile) return;
    try {
      final token = await getFcmToken();
      if (token != null && token.isNotEmpty) {
        await firestore.collection('users').doc(uid).set({
          'fcmTokens': FieldValue.arrayRemove([token]),
        }, SetOptions(merge: true));
      }
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  AppNotification? _toAppNotification(
    RemoteMessage message, {
    bool isRead = false,
  }) {
    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        '';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    if (title.isEmpty && body.isEmpty) return null;
    final route = message.data['route']?.toString();
    final explicitId = message.data['notificationId']?.toString();
    final kindName = message.data['kind']?.toString();
    final kind =
        NotificationKind.values.asNameMap()[kindName] ?? NotificationKind.push;
    return AppNotification(
      id: (explicitId != null && explicitId.isNotEmpty)
          ? explicitId
          : (message.messageId ??
                'fcm_${DateTime.now().millisecondsSinceEpoch}'),
      title: title.isEmpty ? 'MyShelf' : title,
      body: body,
      kind: kind,
      createdAt: message.sentTime ?? DateTime.now(),
      isRead: isRead,
      route: route != null && route.startsWith('/') ? route : null,
    );
  }

  Future<void> dispose() async {
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    await _onTokenRefreshSub?.cancel();
    _onMessageSub = null;
    _onOpenedAppSub = null;
    _onTokenRefreshSub = null;
    _fcmInitialized = false;
  }
}
