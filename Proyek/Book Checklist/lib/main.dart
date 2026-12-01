import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'app.dart';
import 'data/notification_service.dart';
import 'firebase_options.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
    if (_authEmulator.isNotEmpty) {
      final address = _parseEmulatorAddress(_authEmulator);
      await FirebaseAuth.instance.useAuthEmulator(address.$1, address.$2);
    }
    if (_firestoreEmulator.isNotEmpty) {
      final address = _parseEmulatorAddress(_firestoreEmulator);
      FirebaseFirestore.instance.useFirestoreEmulator(address.$1, address.$2);
    }
    if (!kIsWeb) {
      FirebaseMessaging.onBackgroundMessage(
        firebaseMessagingBackgroundHandler,
      );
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
                      'Firebase could not be initialized. Check your '
                      'configuration and try again.',
                      textAlign: TextAlign.center,
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: 8),
                      SelectableText(
                        '${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ],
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
