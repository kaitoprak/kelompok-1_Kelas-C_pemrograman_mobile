import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';

import 'daily_reminder_service.dart';
import 'user_preferences.dart';

/// Cleans up what an account leaves on this device.
///
/// Policy (also shown to the user before deleting the account):
/// * The daily reminder is cancelled on sign-out and on account deletion,
///   so the next person using the device does not get it. It is restored
///   from the account's own preferences on its next sign-in.
/// * On account deletion the account's preferences on this device and the
///   cached copies of its cover images are removed.
/// * Backups the user exported and files they shared live outside the app
///   and are NOT deleted. Cover photos picked by older versions are kept on
///   the device, because they are not tied to an account and may belong to
///   another account on the same device.
///
/// Every step is best effort: a failure here never undoes or blocks the
/// sign-out or the (already completed) account deletion.
class LocalSessionCleaner {
  LocalSessionCleaner({
    required this._reminders,
    required this._preferences,
    Future<void> Function(String url)? evictImage,
  }) : _evictImage = evictImage ?? _evictCachedImage;

  final DailyReminderService _reminders;
  final UserPreferences _preferences;
  final Future<void> Function(String url) _evictImage;

  static Future<void> _evictCachedImage(String url) async {
    await CachedNetworkImage.evictFromCache(url);
  }

  /// Before signing out.
  Future<void> onSignOut() => _attempt('reminder', _reminders.cancel);

  /// After the account was deleted. [imageUrls] are the cover/poster URLs
  /// of the deleted shelf; only http(s) URLs are evicted from the cache.
  Future<void> onAccountDeleted(String uid, Iterable<String?> imageUrls) async {
    await _attempt('reminder', _reminders.cancel);
    await _attempt('preferences', () => _preferences.clear(uid));
    for (final url in imageUrls.whereType<String>().toSet()) {
      if (!url.startsWith('https://') && !url.startsWith('http://')) continue;
      await _attempt('image cache', () => _evictImage(url));
    }
  }

  static Future<void> _attempt(
    String what,
    Future<void> Function() step,
  ) async {
    try {
      await step();
    } catch (_) {
      debugPrint('MyShelf: local $what could not be cleaned up.');
    }
  }
}
