import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/account_deletion_service.dart';
import '../data/auth_repository.dart';
import '../data/cover_storage.dart';
import '../data/daily_reminder_service.dart';
import '../data/media_catalog_service.dart';
import '../data/firestore_media_repository.dart';
import '../data/local_notifications.dart';
import '../data/local_session_cleaner.dart';
import '../data/media_shelf_watcher.dart';
import '../data/push_notification_service.dart';
import '../data/user_preferences.dart';
import '../domain/media_entry.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final firebaseFirestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(firebaseAuthProvider)),
);

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// The current time; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final emailVerificationProvider =
    NotifierProvider<EmailVerificationController, EmailVerificationState>(
      EmailVerificationController.new,
    );

class EmailVerificationState {
  const EmailVerificationState({
    required this.verified,
    this.resendAvailableAt,
  });

  final bool verified;

  /// Until when "Resend" is disabled, to avoid spamming the inbox (and
  /// Firebase's own `too-many-requests` limit).
  final DateTime? resendAvailableAt;
}

/// Whether the signed-in user's email is verified, plus resend handling.
///
/// Verification only gates social features (profile, follow, public
/// sharing) in the UI; the private shelf is always available.
class EmailVerificationController extends Notifier<EmailVerificationState> {
  static const resendCooldown = Duration(seconds: 60);

  @override
  EmailVerificationState build() {
    final user = ref.watch(authStateProvider).asData?.value;
    return EmailVerificationState(verified: user?.emailVerified ?? false);
  }

  /// Time left before [resend] is allowed again, or [Duration.zero].
  Duration get resendCooldownRemaining {
    final availableAt = state.resendAvailableAt;
    if (availableAt == null) return Duration.zero;
    final remaining = availableAt.difference(ref.read(clockProvider)());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Sends the verification email again. Throws [StateError] during the
  /// cooldown, or the Firebase error if sending fails (no cooldown then).
  Future<void> resend() async {
    if (resendCooldownRemaining > Duration.zero) {
      throw StateError('Please wait before sending another email.');
    }
    await ref.read(authRepositoryProvider).sendEmailVerification();
    state = EmailVerificationState(
      verified: state.verified,
      resendAvailableAt: ref.read(clockProvider)().add(resendCooldown),
    );
  }

  /// Asks Firebase whether the email has been verified meanwhile (the user
  /// clicked the link in another app). Returns the new status.
  Future<bool> refresh() async {
    if (state.verified) return true;
    final verified = await ref
        .read(authRepositoryProvider)
        .reloadEmailVerified();
    state = EmailVerificationState(
      verified: verified,
      resendAvailableAt: state.resendAvailableAt,
    );
    return verified;
  }
}

/// Firebase Storage covers, or null when the feature is off (the default;
/// see [coverStorageEnabled]).
final coverStorageProvider = Provider<CoverStorage?>((ref) {
  if (!coverStorageEnabled) return null;
  final auth = ref.watch(firebaseAuthProvider);
  return CoverStorage(
    FirebaseCoverStore(FirebaseStorage.instance),
    currentUid: () => auth.currentUser?.uid,
  );
});

final accountDeletionServiceProvider = Provider<AccountDeletionService>(
  (ref) => AccountDeletionService(
    auth: ref.watch(firebaseAuthProvider),
    cleaner: FirestoreAccountDataCleaner(ref.watch(firebaseFirestoreProvider)),
    deleteCovers: ref.watch(coverStorageProvider)?.deleteAllCovers,
  ),
);

final mediaCatalogProvider = Provider<MediaCatalogService>((ref) {
  final service = MediaCatalogService();
  ref.onDispose(service.close);
  return service;
});

final mediaRepositoryProvider = Provider<FirestoreMediaRepository>(
  (ref) => FirestoreMediaRepository(
    ref.watch(firebaseFirestoreProvider),
    ref.watch(firebaseAuthProvider),
  ),
);

/// The single owner of the local-notifications plugin (push + reminder).
final localNotificationsProvider = Provider<LocalNotifications>((ref) {
  final notifications = LocalNotifications();
  ref.onDispose(notifications.dispose);
  return notifications;
});

final dailyReminderServiceProvider = Provider<DailyReminderService>(
  (ref) => DailyReminderService(local: ref.watch(localNotificationsProvider)),
);

final userPreferencesProvider = Provider<UserPreferences>(
  (ref) => UserPreferences(),
);

final localSessionCleanerProvider = Provider<LocalSessionCleaner>(
  (ref) => LocalSessionCleaner(
    reminders: ref.watch(dailyReminderServiceProvider),
    preferences: ref.watch(userPreferencesProvider),
  ),
);

final pushNotificationServiceProvider = Provider<PushNotificationService>((
  ref,
) {
  final service = PushNotificationService(
    local: ref.watch(localNotificationsProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Registers this device for push notifications whenever a user is signed in.
final pushRegistrationProvider = FutureProvider<PushRegistration>((ref) {
  final user = ref.watch(authStateProvider).asData?.value;
  if (user == null) {
    return const PushRegistration(PushStatus.unsupported);
  }
  return ref.watch(pushNotificationServiceProvider).register(user.uid);
});

/// Live shelf updates run whenever Firebase is initialized, which is always
/// the case in the app. Widget tests that do not set Firebase up keep the
/// one-shot getAll() behaviour.
final shelfRealtimeEnabledProvider = Provider<bool>(
  (ref) => Firebase.apps.isNotEmpty,
);

/// The signed-in user's shelf as a live Firestore stream (with sync
/// metadata). Never emits while signed out or when real-time is disabled.
final shelfSnapshotsProvider = StreamProvider<ShelfSnapshot>((ref) {
  final user = ref.watch(authStateProvider).asData?.value;
  if (user == null || !ref.watch(shelfRealtimeEnabledProvider)) {
    return const Stream.empty();
  }
  return MediaShelfWatcher(ref.watch(firebaseFirestoreProvider))
      .watch(user.uid);
});

/// Whether the shelf on screen is confirmed by the server, pending upload,
/// offline (cached), or failed to sync.
final shelfSyncStatusProvider = Provider<ShelfSyncStatus>((ref) {
  if (!ref.watch(shelfRealtimeEnabledProvider)) return ShelfSyncStatus.unknown;
  final value = ref.watch(shelfSnapshotsProvider);
  return syncStatusFor(
    value.hasValue ? value.value : null,
    hasError: value.hasError,
  );
});

final mediaEntriesProvider =
    AsyncNotifierProvider<MediaEntriesController, List<MediaEntry>>(
      MediaEntriesController.new,
    );

class MediaEntriesController extends AsyncNotifier<List<MediaEntry>> {
  @override
  Future<List<MediaEntry>> build() async {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) return [];
    if (ref.watch(shelfRealtimeEnabledProvider)) {
      // Live: changes from other devices appear without a refresh. Local
      // writes show up at once too (Firestore applies them to the cache
      // first) and are rolled back by Firestore if the server rejects them.
      ref.listen<AsyncValue<ShelfSnapshot>>(shelfSnapshotsProvider, (_, next) {
        if (next is AsyncData<ShelfSnapshot> && state.hasValue) {
          state = AsyncData(next.value.entries);
        }
      });
      final first = await ref.read(shelfSnapshotsProvider.future);
      return first.entries;
    }
    return ref.watch(mediaRepositoryProvider).getAll();
  }

  Future<MediaEntry> save(MediaEntry entry) async {
    final repository = ref.read(mediaRepositoryProvider);
    final entries = state.asData?.value;
    final previousEntries = entries ?? await repository.getAll();
    if (entries == null) state = AsyncData(previousEntries);

    final id = entry.id ?? repository.newEntryId();
    final optimisticEntry = entry.copyWith(id: id);
    final previousEntry = _findEntry(previousEntries, id);
    state = AsyncData(_upsertEntry(previousEntries, optimisticEntry));

    try {
      final saved = await repository.save(
        optimisticEntry,
        wasPublic: previousEntry?.visibility == MediaVisibility.public,
      );
      // The new cover is saved, so the one it replaced can go now.
      if (previousEntry != null && previousEntry.imagePath != saved.imagePath) {
        _discardCover(previousEntry.imagePath);
      }
      final currentEntries = state.asData?.value;
      if (currentEntries == null) {
        state = AsyncData(await repository.getAll());
      } else if (identical(_findEntry(currentEntries, id), optimisticEntry)) {
        state = AsyncData(_upsertEntry(currentEntries, saved));
      }
      return saved;
    } catch (_) {
      // Not saved: a cover uploaded for this save would be orphaned.
      if (entry.imagePath != previousEntry?.imagePath) {
        _discardCover(entry.imagePath);
      }
      final currentEntries = state.asData?.value;
      if (currentEntries != null &&
          identical(_findEntry(currentEntries, id), optimisticEntry)) {
        final rolledBack = currentEntries
            .where((current) => current.id != id)
            .toList();
        if (previousEntry != null) rolledBack.add(previousEntry);
        rolledBack.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        state = AsyncData(rolledBack);
      }
      rethrow;
    }
  }

  Future<void> delete(String id) async {
    final repository = ref.read(mediaRepositoryProvider);
    final entries = state.asData?.value;
    final existing = entries == null
        ? await repository.getById(id)
        : _findEntry(entries, id);
    await repository.delete(
      id,
      wasPublic: existing?.visibility == MediaVisibility.public,
    );
    _discardCover(existing?.imagePath);
    state = AsyncData(
      entries == null
          ? await repository.getAll()
          : entries.where((entry) => entry.id != id).toList(growable: false),
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(ref.read(mediaRepositoryProvider).getAll);
  }

  /// Best-effort removal of a Storage cover that no entry uses any more.
  /// Only the user's own Storage covers are touched (local files and catalog
  /// URLs are ignored). A failure leaves an orphaned file, which account
  /// deletion still cleans up; it never fails the save or delete itself.
  void _discardCover(String? imagePath) {
    final covers = ref.read(coverStorageProvider);
    if (covers == null || !covers.isOwnCover(imagePath)) return;
    unawaited(
      covers.deleteIfOwned(imagePath).catchError((Object _) {
        debugPrint('MyShelf: an unused cover could not be deleted.');
      }),
    );
  }
}

MediaEntry? _findEntry(List<MediaEntry> entries, String id) {
  for (final entry in entries) {
    if (entry.id == id) return entry;
  }
  return null;
}

List<MediaEntry> _upsertEntry(
  List<MediaEntry> entries,
  MediaEntry replacement,
) {
  final updated = [
    ...entries.where((entry) => entry.id != replacement.id),
    replacement,
  ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return updated;
}

final themeModeProvider = AsyncNotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends AsyncNotifier<ThemeMode> {
  static const _key = 'theme_mode';
  final _preferences = SharedPreferencesAsync();

  @override
  Future<ThemeMode> build() async =>
      switch (await _preferences.getString(_key)) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };

  Future<void> set(ThemeMode mode) async {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _preferences.setString(_key, value);
    state = AsyncData(mode);
  }
}

final profileNameProvider =
    AsyncNotifierProvider<ProfileNameController, String>(
      ProfileNameController.new,
    );

class ProfileNameController extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) return 'Reader';
    final displayName = user.displayName?.trim() ?? '';
    if (displayName.isNotEmpty) return displayName;
    final emailName = user.email?.split('@').first;
    if (emailName != null && emailName.isNotEmpty) return emailName;
    // The old account-less key may hold another account's name: it is
    // removed, never adopted.
    final stored = await ref
        .read(userPreferencesProvider)
        .migrateLegacy(user.uid, UserPreferences.profileName, adopt: false);
    return stored ?? 'Reader';
  }

  Future<void> setName(String value) async {
    final name = value.trim().isEmpty ? 'Reader' : value.trim();
    final user = ref.read(firebaseAuthProvider).currentUser;
    if (user != null) {
      await ref
          .read(userPreferencesProvider)
          .set(user.uid, UserPreferences.profileName, name);
      await user.updateDisplayName(name);
    }
    state = AsyncData(name);
  }
}

final dailyReminderProvider =
    AsyncNotifierProvider<DailyReminderController, String?>(
      DailyReminderController.new,
    );

/// The signed-in account's daily reminder time ("HH:mm"), or null.
///
/// Stored per account. On sign-in a saved reminder is scheduled again
/// (without a permission prompt), because sign-out cancels it so it does not
/// fire for the next account on the device.
class DailyReminderController extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) return null;
    // A reminder set by an older version (stored without an account) is
    // adopted by the first account that signs in afterwards.
    final value = await ref
        .read(userPreferencesProvider)
        .migrateLegacy(user.uid, UserPreferences.dailyReminderTime);
    final time = parseReminderTime(value);
    if (time != null) {
      unawaited(
        ref
            .read(dailyReminderServiceProvider)
            .schedule(time, requestPermission: false)
            .catchError((Object _) {
              debugPrint('MyShelf: the daily reminder could not be restored.');
            }),
      );
    }
    return time == null ? null : value;
  }

  Future<void> set(TimeOfDay time) async {
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    if (uid == null) throw StateError('Sign in to set a reminder.');
    final value =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    await ref.read(dailyReminderServiceProvider).schedule(time);
    await ref
        .read(userPreferencesProvider)
        .set(uid, UserPreferences.dailyReminderTime, value);
    state = AsyncData(value);
  }

  Future<void> disable() async {
    await ref.read(dailyReminderServiceProvider).cancel();
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    if (uid != null) {
      await ref
          .read(userPreferencesProvider)
          .remove(uid, UserPreferences.dailyReminderTime);
    }
    state = const AsyncData(null);
  }
}

/// Parses "HH:mm"; null for anything else.
TimeOfDay? parseReminderTime(String? value) {
  final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(value ?? '');
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  if (hour > 23 || minute > 59) return null;
  return TimeOfDay(hour: hour, minute: minute);
}
