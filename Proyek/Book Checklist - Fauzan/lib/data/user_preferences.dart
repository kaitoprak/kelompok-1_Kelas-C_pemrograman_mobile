import 'package:shared_preferences/shared_preferences.dart';

/// Device preferences that belong to one account, stored as `<name>.<uid>`
/// so nothing leaks to another account signed in on the same device.
///
/// Older versions stored them under the bare `<name>`. Those legacy values
/// are handled per preference (see [migrateLegacy]).
class UserPreferences {
  UserPreferences([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  /// Per-account preference names.
  static const profileName = 'profile_name';
  static const dailyReminderTime = 'daily_reminder_time';
  static const all = [profileName, dailyReminderTime];

  static String keyFor(String name, String uid) => '$name.$uid';

  Future<String?> get(String uid, String name) =>
      _preferences.getString(keyFor(name, uid));

  Future<void> set(String uid, String name, String value) =>
      _preferences.setString(keyFor(name, uid), value);

  Future<void> remove(String uid, String name) =>
      _preferences.remove(keyFor(name, uid));

  /// Moves a legacy, account-less value of [name] to [uid] (when [uid] has
  /// none yet) and removes the legacy key, so it cannot reach a second
  /// account. Returns the value now stored for [uid].
  ///
  /// With [adopt] false the legacy value is only removed, never adopted
  /// (for values that may belong to someone else).
  Future<String?> migrateLegacy(
    String uid,
    String name, {
    bool adopt = true,
  }) async {
    final legacy = await _preferences.getString(name);
    final current = await get(uid, name);
    if (legacy == null) return current;
    if (adopt && current == null) await set(uid, name, legacy);
    await _preferences.remove(name);
    return adopt ? current ?? legacy : current;
  }

  /// Forgets everything stored for [uid] (account deletion).
  Future<void> clear(String uid) async {
    for (final name in all) {
      await remove(uid, name);
    }
  }
}
