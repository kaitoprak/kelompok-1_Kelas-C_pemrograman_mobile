import 'media_entry.dart';

/// A user's public identity, stored at `profiles/{uid}`.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.username,
    required this.displayName,
  });

  final String uid;

  /// Unique, lowercase handle (see [usernameError]); shown as `@username`.
  final String username;
  final String displayName;

  String get handle => '@$username';

  String get initial {
    final source = displayName.isNotEmpty ? displayName : username;
    return source.isEmpty
        ? '?'
        : String.fromCharCode(source.runes.first).toUpperCase();
  }

  factory UserProfile.fromMap(String uid, Map<String, Object?> map) {
    final username = map['username'] as String? ?? '';
    final displayName = (map['displayName'] as String? ?? '').trim();
    return UserProfile(
      uid: uid,
      username: username,
      displayName: displayName.isEmpty ? username : displayName,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.uid == uid &&
      other.username == username &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(uid, username, displayName);
}

/// Follower / following totals for one user.
class FollowStats {
  const FollowStats({required this.followers, required this.following});

  final int followers;
  final int following;
}

/// The shared subset of a shelf entry, stored at `public_media/{uid_entryId}`.
///
/// Notes, rating, progress and dates are never part of it.
class PublicMediaEntry {
  const PublicMediaEntry({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.title,
    this.creator = '',
    this.imageUrl = '',
    this.genre = '',
    this.releaseYear,
    this.durationMinutes = 0,
    this.synopsis = '',
    this.totalSeasons = 0,
    this.totalEpisodes = 0,
    this.sharedAt,
  });

  final String id;
  final String ownerId;
  final MediaType type;
  final String title;
  final String creator;
  final String imageUrl;
  final String genre;
  final int? releaseYear;
  final int durationMinutes;
  final String synopsis;
  final int totalSeasons;
  final int totalEpisodes;
  final DateTime? sharedAt;

  /// Parses a `public_media` document; returns null for malformed data so one
  /// bad document never breaks a whole shelf.
  static PublicMediaEntry? tryParse(
    String id,
    Map<String, Object?> map, {
    DateTime? sharedAt,
  }) {
    final typeName = map['type'];
    final title = map['title'];
    final ownerId = map['owner_id'];
    if (typeName is! String || title is! String || ownerId is! String) {
      return null;
    }
    final type = MediaType.values.asNameMap()[typeName];
    if (type == null || title.trim().isEmpty) return null;
    int count(Object? value) => value is num ? value.toInt() : 0;
    return PublicMediaEntry(
      id: id,
      ownerId: ownerId,
      type: type,
      title: title.trim(),
      creator: map['creator'] as String? ?? '',
      imageUrl: map['image_url'] as String? ?? '',
      genre: map['genre'] as String? ?? '',
      releaseYear: map['release_year'] is num
          ? (map['release_year']! as num).toInt()
          : null,
      durationMinutes: count(map['duration_minutes']),
      synopsis: map['synopsis'] as String? ?? '',
      totalSeasons: count(map['total_seasons']),
      totalEpisodes: count(map['total_episodes']),
      sharedAt: sharedAt,
    );
  }

  /// A new, unsaved entry for the viewer's own shelf with this metadata.
  MediaEntry toNewEntry({DateTime? now}) {
    final timestamp = now ?? DateTime.now();
    return MediaEntry(
      type: type,
      title: title,
      creator: creator,
      imageUrl: imageUrl,
      genre: genre,
      releaseYear: releaseYear,
      durationMinutes: durationMinutes,
      synopsis: synopsis,
      totalSeasons: totalSeasons,
      totalEpisodes: totalEpisodes,
      status: statusesFor(type).first,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }
}

const usernameMinLength = 3;
const usernameMaxLength = 20;
final _usernamePattern = RegExp(r'^[a-z0-9_]+$');

/// Lowercases and trims user input, and drops a leading `@`.
String normalizeUsername(String input) {
  final trimmed = input.trim().toLowerCase();
  return trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
}

/// Validation message for a (normalized) username, or null when it is valid.
/// Must match `validUsername` in firestore.rules.
String? usernameError(String username) {
  if (username.length < usernameMinLength) {
    return 'Use at least $usernameMinLength characters';
  }
  if (username.length > usernameMaxLength) {
    return 'Use $usernameMaxLength characters or fewer';
  }
  if (!_usernamePattern.hasMatch(username)) {
    return 'Use only letters, numbers, and underscores';
  }
  return null;
}

/// A public entry from someone the viewer follows, with its owner.
class FeedItem {
  const FeedItem({required this.entry, required this.owner});

  final PublicMediaEntry entry;
  final UserProfile owner;
}
