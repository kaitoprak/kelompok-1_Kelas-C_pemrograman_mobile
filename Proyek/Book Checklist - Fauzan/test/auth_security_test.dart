import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_shelf/data/auth_repository.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/domain/password_policy.dart';
import 'package:my_shelf/domain/social_models.dart';
import 'package:my_shelf/features/account/account_widgets.dart';
import 'package:my_shelf/features/auth_screen.dart';
import 'package:my_shelf/features/social/user_profile_screen.dart';
import 'package:my_shelf/providers/app_providers.dart';
import 'package:my_shelf/providers/social_providers.dart';

import '../integration_test/support/fake_social_repository.dart';

void main() {
  group('PasswordPolicy', () {
    test('accepts a reasonable password', () {
      expect(PasswordPolicy.check('shelf2024'), isNull);
      expect(PasswordPolicy.check('correct horse 9 battery'), isNull);
    });

    test('rejects weak or unusable passwords', () {
      expect(PasswordPolicy.check(''), 'Enter a password.');
      expect(PasswordPolicy.check('abc123'), 'Use at least 8 characters.');
      expect(
        PasswordPolicy.check('abcdefgh'),
        'Use at least one letter and one number.',
      );
      expect(
        PasswordPolicy.check('12345678'),
        'Use at least one letter and one number.',
      );
      expect(
        PasswordPolicy.check('a1' * 65),
        'Use ${PasswordPolicy.maxLength} characters or fewer.',
      );
      expect(
        PasswordPolicy.check('          '),
        'A password cannot be only spaces.',
      );
    });

    test('rejects the email address or its local part', () {
      expect(
        PasswordPolicy.check('reader42', email: 'Reader42@example.test'),
        "Don't use your email address as your password.",
      );
      expect(
        PasswordPolicy.check('r42@ex.io', email: 'r42@ex.io'),
        "Don't use your email address as your password.",
      );
      expect(PasswordPolicy.check('reader43', email: 'reader42@ex.io'), isNull);
    });

    test('messages never contain the password', () {
      for (final password in ['abc', 'abcdefghij', 'hunter2hunter2' * 10]) {
        expect(PasswordPolicy.check(password) ?? '', isNot(contains(password)));
      }
    });
  });

  group('AuthScreen', () {
    late _RecordingAuthRepository auth;

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(auth)],
          child: const MaterialApp(home: AuthScreen()),
        ),
      );
    }

    Finder field(String label) => find.widgetWithText(TextFormField, label);

    setUp(() => auth = _RecordingAuthRepository());

    testWidgets('registration enforces the password policy before calling '
        'Firebase', (tester) async {
      await pump(tester);
      await tester.tap(find.text('New to MyShelf? Create an account'));
      await tester.pumpAndSettle();
      expect(find.text(PasswordPolicy.description), findsOneWidget);

      await tester.enterText(field('Name'), 'Reader');
      await tester.enterText(field('Email'), 'reader@example.test');
      await tester.enterText(field('Password'), 'abc123');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      expect(auth.registered, isEmpty);

      await tester.enterText(field('Password'), 'shelf2024');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(auth.registered, ['reader@example.test']);
    });

    testWidgets('sign-in still accepts an old short password', (tester) async {
      await pump(tester);
      await tester.enterText(field('Email'), 'old@example.test');
      await tester.enterText(field('Password'), 'abc123');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(auth.signedIn, ['old@example.test']);
    });

    testWidgets('a server-side policy rejection is explained', (tester) async {
      auth.registerError = FirebaseAuthException(
        code: 'password-does-not-meet-requirements',
      );
      await pump(tester);
      await tester.tap(find.text('New to MyShelf? Create an account'));
      await tester.pumpAndSettle();
      await tester.enterText(field('Name'), 'Reader');
      await tester.enterText(field('Email'), 'reader@example.test');
      await tester.enterText(field('Password'), 'shelf2024');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Choose a stronger password.'),
        findsOneWidget,
      );
    });
  });

  test('registration sends the verification email', () async {
    final user = _VerificationUser();
    final auth = _SignUpAuth(user);
    await AuthRepository(auth).register(
      email: 'new@example.test',
      password: 'shelf2024',
      displayName: 'New Reader',
    );
    expect(user.verificationEmails, 1);
  });

  group('EmailVerificationController', () {
    late _RecordingAuthRepository auth;
    late DateTime now;

    ProviderContainer container({bool verified = false}) {
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream<User?>.value(
              MockUser(uid: 'alice', isEmailVerified: verified),
            ),
          ),
          authRepositoryProvider.overrideWithValue(auth),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      container.listen(emailVerificationProvider, (_, _) {});
      return container;
    }

    setUp(() {
      auth = _RecordingAuthRepository();
      now = DateTime(2026, 11, 25, 12);
    });

    test('reflects the signed-in user status', () async {
      final unverified = container();
      await unverified.read(authStateProvider.future);
      expect(unverified.read(emailVerificationProvider).verified, isFalse);

      final verified = container(verified: true);
      await verified.read(authStateProvider.future);
      expect(verified.read(emailVerificationProvider).verified, isTrue);
    });

    test('resend has a cooldown against spamming', () async {
      final c = container();
      await c.read(authStateProvider.future);
      final controller = c.read(emailVerificationProvider.notifier);

      await controller.resend();
      expect(auth.verificationEmails, 1);
      expect(
        controller.resendCooldownRemaining,
        EmailVerificationController.resendCooldown,
      );

      now = now.add(const Duration(seconds: 30));
      await expectLater(controller.resend(), throwsStateError);
      expect(auth.verificationEmails, 1);
      expect(controller.resendCooldownRemaining, const Duration(seconds: 30));

      now = now.add(const Duration(seconds: 31));
      expect(controller.resendCooldownRemaining, Duration.zero);
      await controller.resend();
      expect(auth.verificationEmails, 2);
    });

    test('a failed send does not start the cooldown', () async {
      auth.verificationError = FirebaseAuthException(code: 'too-many-requests');
      final c = container();
      await c.read(authStateProvider.future);
      final controller = c.read(emailVerificationProvider.notifier);
      await expectLater(
        controller.resend(),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(controller.resendCooldownRemaining, Duration.zero);
    });

    test('refresh picks up a verification made in another app', () async {
      final c = container();
      await c.read(authStateProvider.future);
      auth.verifiedOnReload = false;
      expect(
        await c.read(emailVerificationProvider.notifier).refresh(),
        isFalse,
      );
      auth.verifiedOnReload = true;
      expect(
        await c.read(emailVerificationProvider.notifier).refresh(),
        isTrue,
      );
      expect(c.read(emailVerificationProvider).verified, isTrue);
    });
  });

  group('email verification in the UI', () {
    late _RecordingAuthRepository auth;
    late FakeSocialRepository social;
    late DateTime now;

    Future<void> pumpRoute(
      WidgetTester tester,
      Widget screen, {
      required bool verified,
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [GoRoute(path: '/', builder: (_, _) => screen)],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => Stream<User?>.value(
                MockUser(
                  uid: 'me',
                  email: 'me@example.test',
                  isEmailVerified: verified,
                ),
              ),
            ),
            authRepositoryProvider.overrideWithValue(auth),
            clockProvider.overrideWithValue(() => now),
            socialRepositoryProvider.overrideWithValue(social),
            mediaEntriesProvider.overrideWith(_EmptyShelf.new),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() {
      auth = _RecordingAuthRepository();
      now = DateTime(2026, 11, 25, 12);
      social = FakeSocialRepository(currentUid: 'me')
        ..profiles['bob'] = const UserProfile(
          uid: 'bob',
          username: 'bob_reads',
          displayName: 'Bob',
        );
    });

    testWidgets('an unverified user cannot follow', (tester) async {
      await pumpRoute(
        tester,
        const UserProfileScreen(uid: 'bob'),
        verified: false,
      );
      await tester.tap(find.text('Follow'));
      await tester.pumpAndSettle();
      expect(social.follows, isEmpty);
      expect(
        find.textContaining('Verify your email to follow'),
        findsOneWidget,
      );
    });

    testWidgets('a verified user can follow', (tester) async {
      await pumpRoute(
        tester,
        const UserProfileScreen(uid: 'bob'),
        verified: true,
      );
      await tester.tap(find.text('Follow'));
      await tester.pumpAndSettle();
      expect(social.follows, contains(('me', 'bob')));
    });

    testWidgets('the verification card resends with a visible cooldown', (
      tester,
    ) async {
      await pumpRoute(
        tester,
        const Scaffold(body: EmailVerificationCard()),
        verified: false,
      );
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.textContaining('me@example.test'), findsOneWidget);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      expect(auth.verificationEmails, 1);
      expect(find.textContaining('Resend in'), findsOneWidget);
      final resend = tester.widget<TextButton>(
        find.ancestor(
          of: find.textContaining('Resend in'),
          matching: find.byType(TextButton),
        ),
      );
      expect(resend.onPressed, isNull);
      // Let the cooldown run out so no timer is left pending.
      now = now.add(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Resend email'), findsOneWidget);
    });

    testWidgets('the card is hidden once verified', (tester) async {
      await pumpRoute(
        tester,
        const Scaffold(body: EmailVerificationCard()),
        verified: true,
      );
      expect(find.text('Verify your email'), findsNothing);
    });
  });
}

class _EmptyShelf extends MediaEntriesController {
  @override
  Future<List<MediaEntry>> build() async => const [];
}

/// Signs up as [user] (the stock mock creates a fresh user instead).
class _SignUpAuth extends MockFirebaseAuth {
  _SignUpAuth(MockUser user) : super(mockUser: user);

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) => signInWithEmailAndPassword(email: email, password: password);
}

// MockUser (firebase_auth_mocks) itself has mutable fields; this subclass
// adds none.
// ignore: must_be_immutable
class _VerificationUser extends MockUser {
  _VerificationUser() : super(uid: 'new', email: 'new@example.test');

  /// Counts sent verification emails (a holder, as MockUser is immutable).
  final List<void> _sent = [];

  int get verificationEmails => _sent.length;

  @override
  Future<void> sendEmailVerification([
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    _sent.add(null);
  }
}

class _RecordingAuthRepository implements AuthRepository {
  final List<String> registered = [];
  final List<String> signedIn = [];
  int verificationEmails = 0;
  bool verifiedOnReload = false;
  FirebaseAuthException? registerError;
  FirebaseAuthException? verificationError;

  @override
  Future<UserCredential> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final error = registerError;
    if (error != null) throw error;
    registered.add(email);
    return MockFirebaseAuth().createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    signedIn.add(email);
    return MockFirebaseAuth().signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> sendEmailVerification() async {
    final error = verificationError;
    if (error != null) throw error;
    verificationEmails++;
  }

  @override
  Future<bool> reloadEmailVerified() async => verifiedOnReload;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
