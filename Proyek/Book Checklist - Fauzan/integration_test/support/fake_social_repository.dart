// In-memory SocialRepository for widget and end-to-end tests.

import 'package:my_shelf/data/social_repository.dart';
import 'package:my_shelf/domain/social_models.dart';

class FakeSocialRepository implements SocialRepository {
  FakeSocialRepository({this.currentUid = 'me'});

  @override
  final String? currentUid;

  final Map<String, UserProfile> profiles = {};

  /// `(followerId, followeeId)` pairs.
  final Set<(String, String)> follows = {};
  final List<PublicMediaEntry> publicEntries = [];

  /// When set, every call fails with this error (simulates being offline).
  Object? failWith;

  void _check() {
    if (failWith case final error?) throw error;
  }

  String get _me => currentUid ?? (throw StateError('Signed out'));

  @override
  Future<UserProfile?> profile(String uid) async {
    _check();
    return profiles[uid];
  }

  @override
  Future<UserProfile> saveProfile({
    required String username,
    required String displayName,
  }) async {
    _check();
    final normalized = normalizeUsername(username);
    final problem = usernameError(normalized);
    if (problem != null) throw ArgumentError(problem);
    if (profiles.values.any((p) => p.username == normalized && p.uid != _me)) {
      throw UsernameTakenException(normalized);
    }
    final saved = UserProfile(
      uid: _me,
      username: normalized,
      displayName: displayName.trim().isEmpty ? normalized : displayName.trim(),
    );
    profiles[_me] = saved;
    return saved;
  }

  @override
  Future<List<UserProfile>> searchUsers(String query) async {
    _check();
    final prefix = normalizeUsername(query);
    return profiles.values.where((p) => p.username.startsWith(prefix)).toList()
      ..sort((a, b) => a.username.compareTo(b.username));
  }

  @override
  Future<bool> isFollowing(String uid) async {
    _check();
    return follows.contains((_me, uid));
  }

  @override
  Future<void> follow(String uid) async {
    _check();
    follows.add((_me, uid));
  }

  @override
  Future<void> unfollow(String uid) async {
    _check();
    follows.remove((_me, uid));
  }

  @override
  Future<FollowStats> followStats(String uid) async {
    _check();
    return FollowStats(
      followers: follows.where((f) => f.$2 == uid).length,
      following: follows.where((f) => f.$1 == uid).length,
    );
  }

  @override
  Future<List<UserProfile>> followers(String uid) async {
    _check();
    return [
      for (final f in follows)
        if (f.$2 == uid && profiles[f.$1] != null) profiles[f.$1]!,
    ];
  }

  @override
  Future<List<UserProfile>> following(String uid) async {
    _check();
    return [
      for (final f in follows)
        if (f.$1 == uid && profiles[f.$2] != null) profiles[f.$2]!,
    ];
  }

  @override
  Future<List<PublicMediaEntry>> publicShelf(String uid) async {
    _check();
    return publicEntries.where((e) => e.ownerId == uid).toList();
  }

  /// Offset-based pages over [publicShelf] (the cursor holds an int).
  @override
  Future<PublicShelfPage> publicShelfPage(
    String uid, {
    PublicShelfCursor? after,
    int pageSize = PublicShelfPage.defaultSize,
  }) async {
    final all = await publicShelf(uid);
    final start = (after?.position as int?) ?? 0;
    final end = (start + pageSize).clamp(0, all.length);
    return PublicShelfPage(
      all.sublist(start.clamp(0, all.length), end),
      next: end < all.length ? PublicShelfCursor(end) : null,
    );
  }

  @override
  Future<List<FeedItem>> followingFeed({int limit = 10}) async {
    _check();
    final followed = {
      for (final f in follows)
        if (f.$1 == _me) f.$2,
    };
    return [
      for (final entry in publicEntries)
        if (followed.contains(entry.ownerId) && profiles[entry.ownerId] != null)
          FeedItem(entry: entry, owner: profiles[entry.ownerId]!),
    ].take(limit).toList();
  }
}
