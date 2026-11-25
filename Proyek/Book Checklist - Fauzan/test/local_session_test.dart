import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/daily_reminder_service.dart';
import 'package:my_shelf/data/local_session_cleaner.dart';
import 'package:my_shelf/data/user_preferences.dart';
import 'package:my_shelf/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory SharedPreferencesAsync (only what UserPreferences uses).
class _MemoryPreferences implements SharedPreferencesAsync {
  final Map<String, String> values = {};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReminders implements DailyReminderService {
  final List<String> calls = [];
  Object? cancelError;

  @override
  Future<void> schedule(TimeOfDay time, {bool requestPermission = true}) async {
    calls.add('schedule ${time.hour}:${time.minute} prompt=$requestPermission');
  }

  @override
  Future<void> cancel() async {
    final error = cancelError;
    if (error != null) throw error;
    calls.add('cancel');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _MemoryPreferences memory;
  late UserPreferences preferences;

  setUp(() {
    memory = _MemoryPreferences();
    preferences = UserPreferences(memory);
  });

  group('UserPreferences', () {
    test('values are kept per account', () async {
      await preferences.set(
        'alice',
        UserPreferences.dailyReminderTime,
        '07:00',
      );
      await preferences.set('bob', UserPreferences.dailyReminderTime, '21:30');
      expect(
        await preferences.get('alice', UserPreferences.dailyReminderTime),
        '07:00',
      );
      expect(
        await preferences.get('bob', UserPreferences.dailyReminderTime),
        '21:30',
      );
      expect(
        await preferences.get('carol', UserPreferences.dailyReminderTime),
        isNull,
      );
    });

    test('a legacy value is adopted once, then gone for others', () async {
      memory.values['daily_reminder_time'] = '20:00';
      expect(
        await preferences.migrateLegacy(
          'alice',
          UserPreferences.dailyReminderTime,
        ),
        '20:00',
      );
      expect(memory.values.containsKey('daily_reminder_time'), isFalse);
      expect(
        await preferences.migrateLegacy(
          'bob',
          UserPreferences.dailyReminderTime,
        ),
        isNull,
      );
    });

    test('a legacy value never overwrites the account own value', () async {
      memory.values['daily_reminder_time'] = '20:00';
      await preferences.set(
        'alice',
        UserPreferences.dailyReminderTime,
        '06:15',
      );
      expect(
        await preferences.migrateLegacy(
          'alice',
          UserPreferences.dailyReminderTime,
        ),
        '06:15',
      );
    });

    test('without adopt, a legacy value is only removed', () async {
      memory.values['profile_name'] = 'Someone else';
      expect(
        await preferences.migrateLegacy(
          'alice',
          UserPreferences.profileName,
          adopt: false,
        ),
        isNull,
      );
      expect(memory.values, isEmpty);
    });

    test('clear removes one account only', () async {
      await preferences.set('alice', UserPreferences.profileName, 'Alice');
      await preferences.set(
        'alice',
        UserPreferences.dailyReminderTime,
        '07:00',
      );
      await preferences.set('bob', UserPreferences.profileName, 'Bob');
      await preferences.clear('alice');
      expect(memory.values, {'profile_name.bob': 'Bob'});
    });
  });

  group('LocalSessionCleaner', () {
    late _FakeReminders reminders;
    late List<String> evicted;
    late LocalSessionCleaner cleaner;

    setUp(() {
      reminders = _FakeReminders();
      evicted = [];
      cleaner = LocalSessionCleaner(
        reminders: reminders,
        preferences: preferences,
        evictImage: (url) async => evicted.add(url),
      );
    });

    test('sign-out cancels the reminder and keeps preferences', () async {
      await preferences.set(
        'alice',
        UserPreferences.dailyReminderTime,
        '07:00',
      );
      await cleaner.onSignOut();
      expect(reminders.calls, ['cancel']);
      expect(memory.values, isNotEmpty);
    });

    test('account deletion cancels the reminder, clears that account and '
        'evicts its cached network images', () async {
      await preferences.set(
        'alice',
        UserPreferences.dailyReminderTime,
        '07:00',
      );
      await preferences.set('bob', UserPreferences.dailyReminderTime, '08:00');
      await cleaner.onAccountDeleted('alice', [
        'https://firebasestorage.googleapis.com/v0/b/x/o/users%2Falice%2Fa.jpg',
        'https://covers.openlibrary.org/b/id/1-L.jpg',
        'https://covers.openlibrary.org/b/id/1-L.jpg', // duplicate
        '/data/user/0/app/covers/cover_1.jpg', // local file: kept
        'data:image/jpeg;base64,AAAA',
        null,
      ]);
      expect(reminders.calls, ['cancel']);
      expect(memory.values, {'daily_reminder_time.bob': '08:00'});
      expect(evicted, [
        'https://firebasestorage.googleapis.com/v0/b/x/o/users%2Falice%2Fa.jpg',
        'https://covers.openlibrary.org/b/id/1-L.jpg',
      ]);
    });

    test('a failing step does not stop the others or throw', () async {
      reminders.cancelError = StateError('plugin missing');
      await preferences.set('alice', UserPreferences.profileName, 'Alice');
      await expectLater(
        cleaner.onAccountDeleted('alice', ['https://x.test/a.jpg']),
        completes,
      );
      expect(memory.values, isEmpty);
      expect(evicted, ['https://x.test/a.jpg']);
      await expectLater(cleaner.onSignOut(), completes);
    });
  });

  group('DailyReminderController', () {
    late _FakeReminders reminders;

    ProviderContainer container(User? user) {
      final c = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream<User?>.value(user)),
          firebaseAuthProvider.overrideWithValue(
            MockFirebaseAuth(
              signedIn: user != null,
              mockUser: user as MockUser?,
            ),
          ),
          userPreferencesProvider.overrideWithValue(preferences),
          dailyReminderServiceProvider.overrideWithValue(reminders),
        ],
      );
      addTearDown(c.dispose);
      c.listen(dailyReminderProvider, (_, _) {});
      return c;
    }

    Future<String?> settle(ProviderContainer c) async {
      await c.read(authStateProvider.future);
      return c.read(dailyReminderProvider.future);
    }

    setUp(() => reminders = _FakeReminders());

    test('restores the account reminder on sign-in without a prompt', () async {
      await preferences.set(
        'alice',
        UserPreferences.dailyReminderTime,
        '20:30',
      );
      final c = container(MockUser(uid: 'alice'));
      expect(await settle(c), '20:30');
      await pumpEventQueue();
      expect(reminders.calls, ['schedule 20:30 prompt=false']);
    });

    test('another account on the device does not get it', () async {
      await preferences.set(
        'alice',
        UserPreferences.dailyReminderTime,
        '20:30',
      );
      final c = container(MockUser(uid: 'bob'));
      expect(await settle(c), isNull);
      await pumpEventQueue();
      expect(reminders.calls, isEmpty);
    });

    test('signed out: no reminder and no scheduling', () async {
      final c = container(null);
      expect(await settle(c), isNull);
      expect(reminders.calls, isEmpty);
    });

    test('setting and disabling are stored for the account', () async {
      final c = container(MockUser(uid: 'alice'));
      await settle(c);
      await c
          .read(dailyReminderProvider.notifier)
          .set(const TimeOfDay(hour: 7, minute: 5));
      expect(memory.values, {'daily_reminder_time.alice': '07:05'});
      expect(reminders.calls.last, 'schedule 7:5 prompt=true');

      await c.read(dailyReminderProvider.notifier).disable();
      expect(memory.values, isEmpty);
      expect(reminders.calls.last, 'cancel');
    });

    test('a reminder set by an older version is adopted', () async {
      memory.values['daily_reminder_time'] = '21:00';
      final c = container(MockUser(uid: 'alice'));
      expect(await settle(c), '21:00');
      expect(memory.values, {'daily_reminder_time.alice': '21:00'});
    });
  });
}
