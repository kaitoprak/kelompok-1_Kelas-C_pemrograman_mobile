import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_shelf/app.dart';
import 'package:my_shelf/core/utils/error_messages.dart';
import 'package:my_shelf/data/cover_storage.dart';
import 'package:my_shelf/providers/app_providers.dart';
import 'package:my_shelf/providers/social_providers.dart';

import '../integration_test/support/fake_social_repository.dart';
import '../integration_test/support/user_journey.dart';

void main() {
  group('friendlyErrorMessage', () {
    test('explains common Firebase errors without technical text', () {
      final offline = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'The service is currently unavailable. grpc status 14',
      );
      expect(friendlyErrorMessage(offline), contains('internet connection'));
      expect(friendlyErrorMessage(offline), isNot(contains('grpc')));
      expect(
        friendlyErrorMessage(
          FirebaseException(plugin: 'x', code: 'permission-denied'),
        ),
        contains('permission'),
      );
      expect(
        friendlyErrorMessage(FirebaseAuthException(code: 'too-many-requests')),
        contains('Too many requests'),
      );
    });

    test('keeps the app own readable messages', () {
      expect(
        friendlyErrorMessage(
          StateError('Notification permission was not granted.'),
        ),
        'Notification permission was not granted.',
      );
      expect(
        friendlyErrorMessage(
          const CoverValidationException('The image is too large.'),
        ),
        'The image is too large.',
      );
    });

    test('hides anything unknown', () {
      expect(
        friendlyErrorMessage(Exception('SocketException: 10.0.0.1:443')),
        'Something went wrong. Please try again.',
      );
    });
  });

  group('navigation', () {
    late StreamController<User?> auth;

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      auth = StreamController<User?>();
      addTearDown(auth.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => auth.stream),
            mediaEntriesProvider.overrideWith(
              InMemoryMediaEntriesController.new,
            ),
            socialRepositoryProvider.overrideWithValue(
              FakeSocialRepository(currentUid: FakeUser().uid),
            ),
          ],
          child: const MyShelfApp(),
        ),
      );
      auth.add(FakeUser());
      await pumpUntilFound(tester, find.text('MyShelf'));
      await tester.pumpAndSettle();
    }

    BuildContext routerContext(WidgetTester tester) =>
        tester.element(find.byType(NavigationBar));

    testWidgets('an unknown or malformed link shows a friendly page', (
      tester,
    ) async {
      await pumpApp(tester);
      routerContext(tester).go('/entry/new/podcast');
      await tester.pumpAndSettle();
      expect(find.text('This page does not exist.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Go to Home'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);

      routerContext(tester).go('/no/such/page');
      await tester.pumpAndSettle();
      expect(find.text('This page does not exist.'), findsOneWidget);

      // The app router is a global singleton: leave it on Home for the
      // next test.
      await tester.tap(find.text('Go to Home'));
      await tester.pumpAndSettle();
    });

    testWidgets('after sign-out the next account starts on Home', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);

      auth.add(null); // signed out
      await tester.pumpAndSettle();
      auth.add(FakeUser()); // next account signs in
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Profile'), findsNothing);
    });
  });
}
