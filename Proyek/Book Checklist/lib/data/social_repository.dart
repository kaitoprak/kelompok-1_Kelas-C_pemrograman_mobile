import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/social_models.dart';

/// Thrown when someone else already owns the requested username.
class UsernameTakenException implements Exception {
  const UsernameTakenException(this.username);

  final String username;

  @override
  String toString() => '@$username is already taken';
}

/// Profiles, follows and public shelves. Everything runs on Firestore alone
/// (no Cloud Functions), so counts and feeds are computed when read.
abstract interface class SocialRepository {
  String? get currentUid;

  Future<UserProfile?> profile(String uid);

  /// Creates or updates the signed-in user's profile.
  ///
  /// Throws [UsernameTakenException] when [username] belongs to someone else.
  Future<UserProfile> saveProfile({
    required String username,
    required String displayName,
  });

  /// Profiles whose username starts with [query] (normalized).
  Future<List<UserProfile>> searchUsers(String query);

  Future<bool> isFollowing(String uid);
  Future<void> follow(String uid);
  Future<void> unfollow(String uid);

  Future<FollowStats> followStats(String uid);
  Future<List<UserProfile>> followers(String uid);
  Future<List<UserProfile>> following(String uid);

  /// Realtime stream of user IDs currently following [uid].
  Stream<List<String>> watchFollowerIds(String uid);

  /// Public entries shared by [uid], newest first.
  Future<List<PublicMediaEntry>> publicShelf(String uid);

  /// Newest public entries from people the signed-in user follows.
  Future<List<FeedItem>> followingFeed({int limit = 10});
}

class FirestoreSocialRepository implements SocialRepository {
  FirestoreSocialRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Firestore allows at most 30 values in an `in` / `whereIn` filter.
  static const _inLimit = 30;
  static const _listLimit = 100;

  CollectionReference<Map<String, dynamic>> get _profiles =>
      _firestore.collection('profiles');
  CollectionReference<Map<String, dynamic>> get _usernames =>
      _firestore.collection('usernames');
  CollectionReference<Map<String, dynamic>> get _follows =>
      _firestore.collection('follows');
  CollectionReference<Map<String, dynamic>> get _publicMedia =>
      _firestore.collection('public_media');

  @override
  String? get currentUid => _auth.currentUser?.uid;

  String get _uid {
    final uid = currentUid;
    if (uid == null) throw StateError('Sign in to use social features.');
    return uid;
  }

  static String followId(String followerId, String followeeId) =>
      '${followerId}_$followeeId';

  @override
  Future<UserProfile?> profile(String uid) async {
    final snapshot = await _profiles.doc(uid).get();
    final data = snapshot.data();
    return data == null ? null : UserProfile.fromMap(uid, data);
  }

  @override
  Future<UserProfile> saveProfile({
    required String username,
    required String displayName,
  }) async {
    final uid = _uid;
    final normalized = normalizeUsername(username);
    final problem = usernameError(normalized);
    if (problem != null) {
      throw ArgumentError.value(username, 'username', problem);
    }
    final name = displayName.trim().isEmpty ? normalized : displayName.trim();

    final current = await profile(uid);
    final changesUsername = current?.username != normalized;
    final usernameDoc = _usernames.doc(normalized);
    if (changesUsername) {
      final owner = (await usernameDoc.get()).data()?['uid'];
      if (owner != null && owner != uid) {
        throw UsernameTakenException(normalized);
      }
    }

    // The rules check that profile and username claim agree, so both are
    // written in one batch (and the old username is released in it too).
    final batch = _firestore.batch()
      ..set(_profiles.doc(uid), {
        'uid': uid,
        'username': normalized,
        'displayName': name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    if (changesUsername) {
      batch.set(usernameDoc, {'uid': uid});
      if (current != null && current.username.isNotEmpty) {
        batch.delete(_usernames.doc(current.username));
      }
    }
    try {
      await batch.commit();
    } on FirebaseException catch (error) {
      // Someone claimed the name between our check and the write.
      if (changesUsername && error.code == 'permission-denied') {
        throw UsernameTakenException(normalized);
      }
      rethrow;
    }
    return UserProfile(uid: uid, username: normalized, displayName: name);
  }

  @override
  Future<List<UserProfile>> searchUsers(String query) async {
    final prefix = normalizeUsername(query);
    if (prefix.isEmpty) return const [];
    final snapshot = await _profiles
        .where('username', isGreaterThanOrEqualTo: prefix)
        .where('username', isLessThan: '$prefix')
        .orderBy('username')
        .limit(20)
        .get();
    return [
      for (final doc in snapshot.docs) UserProfile.fromMap(doc.id, doc.data()),
    ];
  }

  @override
  Future<bool> isFollowing(String uid) async =>
      (await _follows.doc(followId(_uid, uid)).get()).exists;

  @override
  Future<void> follow(String uid) async {
    final me = _uid;
    if (uid == me) {
      throw ArgumentError.value(uid, 'uid', 'Cannot follow yourself');
    }
    await _follows.doc(followId(me, uid)).set({
      'followerId': me,
      'followeeId': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> unfollow(String uid) =>
      _follows.doc(followId(_uid, uid)).delete();

  @override
  Future<FollowStats> followStats(String uid) async {
    final results = await Future.wait([
      _follows.where('followeeId', isEqualTo: uid).count().get(),
      _follows.where('followerId', isEqualTo: uid).count().get(),
    ]);
    return FollowStats(
      followers: results[0].count ?? 0,
      following: results[1].count ?? 0,
    );
  }

  @override
  Future<List<UserProfile>> followers(String uid) async {
    final snapshot = await _follows
        .where('followeeId', isEqualTo: uid)
        .limit(_listLimit)
        .get();
    return _profilesFor([
      for (final doc in snapshot.docs) doc.data()['followerId'] as String,
    ]);
  }

  @override
  Future<List<UserProfile>> following(String uid) async =>
      _profilesFor(await _followingIds(uid));

  @override
  Stream<List<String>> watchFollowerIds(String uid) => _follows
      .where('followeeId', isEqualTo: uid)
      .limit(_listLimit)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            if (doc.data()['followerId'] is String)
              doc.data()['followerId'] as String,
        ],
      );

  Future<List<String>> _followingIds(String uid) async {
    final snapshot = await _follows
        .where('followerId', isEqualTo: uid)
        .limit(_listLimit)
        .get();
    return [
      for (final doc in snapshot.docs) doc.data()['followeeId'] as String,
    ];
  }

  Future<List<UserProfile>> _profilesFor(List<String> uids) async {
    final profiles = <UserProfile>[];
    for (final chunk in chunked(uids, _inLimit)) {
      final snapshot = await _profiles
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      profiles.addAll(
        snapshot.docs.map((doc) => UserProfile.fromMap(doc.id, doc.data())),
      );
    }
    return profiles..sort((a, b) => a.username.compareTo(b.username));
  }

  @override
  Future<List<PublicMediaEntry>> publicShelf(String uid) async {
    final snapshot = await _publicMedia
        .where('owner_id', isEqualTo: uid)
        .orderBy('shared_at', descending: true)
        .limit(_listLimit)
        .get();
    return _parseAndSort(snapshot.docs);
  }

  @override
  Future<List<FeedItem>> followingFeed({int limit = 10}) async {
    final followed = await _followingIds(_uid);
    if (followed.isEmpty) return const [];
    final entries = <PublicMediaEntry>[];
    for (final chunk in chunked(followed, _inLimit)) {
      final snapshot = await _publicMedia
          .where('owner_id', whereIn: chunk)
          .orderBy('shared_at', descending: true)
          .limit(limit)
          .get();
      entries.addAll(_parseAndSort(snapshot.docs));
    }
    entries.sort(_newestFirst);
    final newest = entries.take(limit).toList();
    final owners = {
      for (final profile in await _profilesFor(
        newest.map((e) => e.ownerId).toSet().toList(),
      ))
        profile.uid: profile,
    };
    return [
      for (final entry in newest)
        if (owners[entry.ownerId] case final owner?)
          FeedItem(entry: entry, owner: owner),
    ];
  }

  static List<PublicMediaEntry> _parseAndSort(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final entries = [
      for (final doc in docs)
        ?PublicMediaEntry.tryParse(
          doc.id,
          doc.data(),
          sharedAt: (doc.data()['shared_at'] as Timestamp?)?.toDate(),
        ),
    ];
    return entries..sort(_newestFirst);
  }

  static int _newestFirst(PublicMediaEntry a, PublicMediaEntry b) =>
      (b.sharedAt ?? DateTime(0)).compareTo(a.sharedAt ?? DateTime(0));
}

/// Splits [items] into lists of at most [size] elements.
List<List<T>> chunked<T>(List<T> items, int size) => [
  for (var i = 0; i < items.length; i += size)
    items.sublist(i, i + size > items.length ? items.length : i + size),
];
