import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/social_repository.dart';
import '../domain/social_models.dart';
import 'app_providers.dart';
import 'notification_providers.dart';

final socialRepositoryProvider = Provider<SocialRepository>(
  (ref) => FirestoreSocialRepository(
    ref.watch(firebaseFirestoreProvider),
    ref.watch(firebaseAuthProvider),
  ),
);

/// The signed-in user's own profile, or null until they pick a username.
final myProfileProvider = FutureProvider.autoDispose<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).asData?.value;
  if (user == null) return Future.value(null);
  return ref.watch(socialRepositoryProvider).profile(user.uid);
});

final userProfileProvider = FutureProvider.autoDispose
    .family<UserProfile?, String>(
      (ref, uid) => ref.watch(socialRepositoryProvider).profile(uid),
    );

final followStatsProvider = FutureProvider.autoDispose
    .family<FollowStats, String>(
      (ref, uid) => ref.watch(socialRepositoryProvider).followStats(uid),
    );

final isFollowingProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, uid) => ref.watch(socialRepositoryProvider).isFollowing(uid),
);

final followersProvider = FutureProvider.autoDispose
    .family<List<UserProfile>, String>(
      (ref, uid) => ref.watch(socialRepositoryProvider).followers(uid),
    );

final followingProvider = FutureProvider.autoDispose
    .family<List<UserProfile>, String>(
      (ref, uid) => ref.watch(socialRepositoryProvider).following(uid),
    );

final publicShelfProvider = FutureProvider.autoDispose
    .family<List<PublicMediaEntry>, String>(
      (ref, uid) => ref.watch(socialRepositoryProvider).publicShelf(uid),
    );

final followingFeedProvider = FutureProvider.autoDispose<List<FeedItem>>((ref) {
  final user = ref.watch(authStateProvider).asData?.value;
  if (user == null) return Future.value(const []);
  return ref.watch(socialRepositoryProvider).followingFeed(limit: 5);
});

/// Follows or unfollows [uid] and refreshes everything that depends on it.
Future<void> setFollowing(WidgetRef ref, String uid, bool follow) async {
  final repository = ref.read(socialRepositoryProvider);
  await (follow ? repository.follow(uid) : repository.unfollow(uid));
  if (follow) {
    unawaited(ref.read(pushRelayServiceProvider).notifyFollow(uid));
  }
  ref
    ..invalidate(isFollowingProvider(uid))
    ..invalidate(followStatsProvider(uid))
    ..invalidate(followersProvider(uid))
    ..invalidate(followingFeedProvider);
  final me = repository.currentUid;
  if (me != null) {
    ref
      ..invalidate(followStatsProvider(me))
      ..invalidate(followingProvider(me));
  }
}
