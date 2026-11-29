import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../domain/friend.dart';
import '../domain/media_entry.dart';
import '../providers/app_providers.dart';

/// A single activity item from a friend's shelf.
class FriendActivity {
  final String friendName;
  final String friendUid;
  final MediaEntry entry;

  const FriendActivity({
    required this.friendName,
    required this.friendUid,
    required this.entry,
  });
}

/// Provides a stream of the current user's friends.
final friendsProvider = StreamProvider.autoDispose<List<Friend>>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.when(
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
    data: (user) {
      if (user == null) return const Stream.empty();
      return FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('friends')
          .snapshots()
          .map((snap) => snap.docs
              .map((doc) => Friend.fromDocument(
                  doc as DocumentSnapshot<Map<String, dynamic>>))
              .toList());
    },
  );
});

/// Fetches the 10 most recent shelf entries across all friends,
/// sorted newest first.
final friendsActivityProvider =
    FutureProvider.autoDispose<List<FriendActivity>>((ref) async {
  final authState = ref.watch(authStateProvider);
  final currentUser = authState.asData?.value;
  if (currentUser == null) return [];

  // Get the current user's friend list.
  final friendsSnap = await FirebaseFirestore.instance
      .collection('users')
      .doc(currentUser.uid)
      .collection('friends')
      .get();

  if (friendsSnap.docs.isEmpty) return [];

  // For each friend, fetch their 5 most recent entries.
  final futures = friendsSnap.docs.map((friendDoc) async {
    final friendName =
        (friendDoc.data()['displayName'] as String?) ?? 'Friend';
    final entriesSnap = await FirebaseFirestore.instance
        .collection('users')
        .doc(friendDoc.id)
        .collection('entries')
        .orderBy('updatedAt', descending: true)
        .limit(5)
        .get();

    return entriesSnap.docs.map((entryDoc) {
      final data = entryDoc.data();
      data['id'] = entryDoc.id;
      return FriendActivity(
        friendName: friendName,
        friendUid: friendDoc.id,
        entry: MediaEntry.fromMap(data),
      );
    }).toList();
  });

  final nested = await Future.wait(futures);
  final flat = nested.expand((list) => list).toList();

  // Sort all items newest-first and return the top 10.
  flat.sort((a, b) => b.entry.updatedAt.compareTo(a.entry.updatedAt));
  return flat.take(10).toList();
});

/// Adds a friend by their email address.
Future<void> addFriendByEmail(String email, WidgetRef ref) async {
  final authState = ref.read(authStateProvider);
  final currentUser = authState.whenOrNull(data: (u) => u);
  if (currentUser == null) throw Exception('User not signed in');

  final query = await FirebaseFirestore.instance
      .collection('users')
      .where('email', isEqualTo: email)
      .limit(1)
      .get();
  if (query.docs.isEmpty) throw Exception('No user found with that email');
  final targetDoc = query.docs.first;

  await FirebaseFirestore.instance
      .collection('users')
      .doc(currentUser.uid)
      .collection('friends')
      .doc(targetDoc.id)
      .set({
    'displayName': targetDoc['displayName'] ?? 'Unnamed',
    'email': targetDoc['email'] ?? '',
    if (targetDoc['photoUrl'] != null) 'photoUrl': targetDoc['photoUrl'],
  });
}

/// Adds a friend by their username (displayName).
Future<void> addFriendByUsername(String username, WidgetRef ref) async {
  final authState = ref.read(authStateProvider);
  final currentUser = authState.whenOrNull(data: (u) => u);
  if (currentUser == null) throw Exception('User not signed in');

  final query = await FirebaseFirestore.instance
      .collection('users')
      .where('displayName', isEqualTo: username)
      .limit(1)
      .get();
  if (query.docs.isEmpty) throw Exception('No user found with that username');
  final targetDoc = query.docs.first;

  await FirebaseFirestore.instance
      .collection('users')
      .doc(currentUser.uid)
      .collection('friends')
      .doc(targetDoc.id)
      .set({
    'displayName': targetDoc['displayName'] ?? 'Unnamed',
    'email': targetDoc['email'] ?? '',
    if (targetDoc['photoUrl'] != null) 'photoUrl': targetDoc['photoUrl'],
  });
}

/// Removes a friend by their UID.
Future<void> removeFriend(String friendUid, WidgetRef ref) async {
  final authState = ref.read(authStateProvider);
  final currentUser = authState.whenOrNull(data: (u) => u);
  if (currentUser == null) throw Exception('User not signed in');

  await FirebaseFirestore.instance
      .collection('users')
      .doc(currentUser.uid)
      .collection('friends')
      .doc(friendUid)
      .delete();
}
