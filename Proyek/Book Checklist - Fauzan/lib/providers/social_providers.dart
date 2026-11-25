import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/social_repository.dart';
import '../domain/social_models.dart';
import 'app_providers.dart';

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

final followingFeedProvider = FutureProvider.autoDispose<List<FeedItem>>((ref) {
  final user = ref.watch(authStateProvider).asData?.value;
  if (user == null) return Future.value(const []);
  return ref.watch(socialRepositoryProvider).followingFeed(limit: 5);
});

/// Follows or unfollows [uid] and refreshes everything that depends on it.
Future<void> setFollowing(WidgetRef ref, String uid, bool follow) async {
  final repository = ref.read(socialRepositoryProvider);
  await (follow ? repository.follow(uid) : repository.unfollow(uid));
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

/// A public shelf loaded page by page (see [SocialRepository.publicShelfPage]).
class PublicShelfState {
  const PublicShelfState({
    required this.entries,
    this.next,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  final List<PublicMediaEntry> entries;
  final PublicShelfCursor? next;
  final bool loadingMore;
  final bool loadMoreFailed;

  bool get hasMore => next != null;
}

final publicShelfPagesProvider = AsyncNotifierProvider.autoDispose
    .family<PublicShelfController, PublicShelfState, String>(
      PublicShelfController.new,
    );

/// Loads the first page on build; [loadMore] appends the next one. Refresh
/// with `ref.invalidate(publicShelfPagesProvider(uid))`.
class PublicShelfController extends AsyncNotifier<PublicShelfState> {
  PublicShelfController(this.uid);

  final String uid;

  @override
  Future<PublicShelfState> build() async {
    final page = await ref.watch(socialRepositoryProvider).publicShelfPage(uid);
    return PublicShelfState(entries: page.entries, next: page.next);
  }

  /// Appends the next page. Entries already shown are not repeated, even if
  /// the shelf changed meanwhile. Does nothing while loading or at the end.
  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      PublicShelfState(
        entries: current.entries,
        next: current.next,
        loadingMore: true,
      ),
    );
    try {
      final page = await ref
          .read(socialRepositoryProvider)
          .publicShelfPage(uid, after: current.next);
      final seen = {for (final entry in current.entries) entry.id};
      state = AsyncData(
        PublicShelfState(
          entries: [
            ...current.entries,
            for (final entry in page.entries)
              if (seen.add(entry.id)) entry,
          ],
          next: page.next,
        ),
      );
    } catch (_) {
      state = AsyncData(
        PublicShelfState(
          entries: current.entries,
          next: current.next,
          loadMoreFailed: true,
        ),
      );
    }
  }
}
