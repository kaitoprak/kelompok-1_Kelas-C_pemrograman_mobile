import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show databaseFactoryFfiWeb;

import 'app.dart';
import 'data/push_notification_service.dart';
import 'firebase_options.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }
  runApp(const FirebaseBootstrap());
}

const _authEmulator = String.fromEnvironment('FIREBASE_AUTH_EMULATOR_HOST');
const _firestoreEmulator = String.fromEnvironment('FIRESTORE_EMULATOR_HOST');

class FirebaseBootstrap extends StatefulWidget {
  const FirebaseBootstrap({super.key});

  @override
  State<FirebaseBootstrap> createState() => _FirebaseBootstrapState();
}

class _FirebaseBootstrapState extends State<FirebaseBootstrap> {
  late Future<FirebaseApp> _initialization;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  void _initialize() {
    _initialization = _initializeFirebase();
  }

  Future<FirebaseApp> _initializeFirebase() async {
    final app =
        await (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? Firebase.initializeApp()
            : Firebase.initializeApp(
                options: DefaultFirebaseOptions.currentPlatform,
              ));
    await _activateAppCheck();
    if (PushNotificationService.isSupported) {
      // Data-only pushes that arrive while the app is in the background or
      // terminated (see firebaseMessagingBackgroundHandler).
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    }
    if (_authEmulator.isNotEmpty) {
      final address = _parseEmulatorAddress(_authEmulator);
      await FirebaseAuth.instance.useAuthEmulator(address.$1, address.$2);
    }
    if (_firestoreEmulator.isNotEmpty) {
      final address = _parseEmulatorAddress(_firestoreEmulator);
      FirebaseFirestore.instance.useFirestoreEmulator(address.$1, address.$2);
    }
    return app;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<FirebaseApp>(
    future: _initialization,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return MaterialApp(
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 44),
                    const SizedBox(height: 16),
                    const Text(
                      'Firebase could not be initialized. Check the Firebase '
                      'dart-defines and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(_initialize),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      if (snapshot.connectionState != ConnectionState.done) {
        return const MaterialApp(
          home: Scaffold(body: Center(child: CircularProgressIndicator())),
        );
      }

      return const ProviderScope(child: MyShelfApp());
    },
  );
}

/// App Check (see README "App Check"). On by default so the Firebase
/// Console can show how many requests come from genuine apps *before*
/// enforcement is switched on there; it never blocks anything by itself.
/// `--dart-define=APP_CHECK=false` turns it off.
const _appCheckEnabled = bool.fromEnvironment('APP_CHECK', defaultValue: true);

/// reCAPTCHA v3 site key for web builds (public); App Check is skipped on
/// the web without it.
const _appCheckWebSiteKey = String.fromEnvironment(
  'APP_CHECK_WEB_RECAPTCHA_SITE_KEY',
);

Future<void> _activateAppCheck() async {
  if (!_appCheckEnabled) return;
  try {
    if (kIsWeb) {
      if (_appCheckWebSiteKey.isEmpty) return;
      await FirebaseAppCheck.instance.activate(
        providerWeb: ReCaptchaV3Provider(_appCheckWebSiteKey),
      );
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    // Debug builds use the debug provider: it prints a debug token to the
    // log, which a developer registers in the Firebase Console. No token is
    // ever stored in the code. Release and profile builds attest with Play
    // Integrity (Android) or App Attest, falling back to DeviceCheck (iOS).
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );
  } catch (error) {
    // Without enforcement the app keeps working; only the metrics suffer.
    debugPrint('App Check could not be activated: $error');
  }
}

(String, int) _parseEmulatorAddress(String value) {
  final separator = value.lastIndexOf(':');
  if (separator <= 0 || separator == value.length - 1) {
    throw FormatException('Expected emulator address as host:port: $value');
  }
  final port = int.tryParse(value.substring(separator + 1));
  if (port == null || port < 1 || port > 65535) {
    throw FormatException('Invalid emulator port in address: $value');
  }
  return (value.substring(0, separator), port);
}
