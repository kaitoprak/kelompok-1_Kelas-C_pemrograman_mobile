import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/shelf_widgets.dart';
import '../../domain/media_entry.dart';
import '../../domain/social_models.dart';
import '../../providers/social_providers.dart';
import 'social_widgets.dart';

/// Someone's public profile: follow button, counts, and their public shelf.
class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key, required this.uid});

  final String uid;

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  MediaType? _type;

  Future<void> _refresh() async {
    ref
      ..invalidate(userProfileProvider(widget.uid))
      ..invalidate(followStatsProvider(widget.uid))
      ..invalidate(isFollowingProvider(widget.uid))
      ..invalidate(publicShelfProvider(widget.uid));
    await ref
        .read(publicShelfProvider(widget.uid).future)
        .catchError((Object _) => const <PublicMediaEntry>[]);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider(widget.uid));
    return Scaffold(
      appBar: AppBar(title: Text(profile.asData?.value?.handle ?? 'Profile')),
      body: SafeArea(
        child: profile.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => LoadingFailure(
            message: 'This profile could not be loaded. Check your internet connection.',
            onRetry: _refresh,
          ),
          data: (user) => user == null
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: EmptyState(
                    title: 'Profile not found',
                    message: 'This person has not set up a public profile.',
                    icon: Icons.person_off_outlined,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      _ProfileHeader(profile: user),
                      const SizedBox(height: 24),
                      const SectionHeading('Public shelf'),
                      const SizedBox(height: 10),
                      MediaTypeFilter(
                        selected: _type,
                        onChanged: (type) => setState(() => _type = type),
                      ),
                      const SizedBox(height: 14),
                      _PublicShelf(profile: user, type: _type),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMe = ref.watch(socialRepositoryProvider).currentUid == profile.uid;
    final stats = ref.watch(followStatsProvider(profile.uid)).asData?.value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                UserAvatar(profile: profile, radius: 31),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.displayName,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(profile.handle),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 4,
              children: [
                TextButton(
                  onPressed: () =>
                      context.push('/user/${profile.uid}/followers'),
                  child: Text('${stats?.followers ?? '–'} followers'),
                ),
                TextButton(
                  onPressed: () =>
                      context.push('/user/${profile.uid}/following'),
                  child: Text('${stats?.following ?? '–'} following'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (isMe)
              OutlinedButton.icon(
                onPressed: () => showProfileEditor(context, current: profile),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profile'),
              )
            else
              _FollowButton(uid: profile.uid),
          ],
        ),
      ),
    );
  }
}

class _FollowButton extends ConsumerStatefulWidget {
  const _FollowButton({required this.uid});

  final String uid;

  @override
  ConsumerState<_FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<_FollowButton> {
  bool _busy = false;

  Future<void> _toggle(bool follow) async {
    setState(() => _busy = true);
    try {
      await setFollowing(ref, widget.uid, follow);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              follow
                  ? 'Could not follow. Check your internet connection.'
                  : 'Could not unfollow. Check your internet connection.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final following = ref.watch(isFollowingProvider(widget.uid));
    final value = following.asData?.value;
    final busy = _busy || following.isLoading;
    if (following.hasError) {
      return OutlinedButton(
        onPressed: () => ref.invalidate(isFollowingProvider(widget.uid)),
        child: const Text('Retry'),
      );
    }
    return value == true
        ? OutlinedButton.icon(
            onPressed: busy ? null : () => _toggle(false),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Following'),
          )
        : FilledButton.icon(
            onPressed: busy ? null : () => _toggle(true),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Follow'),
          );
  }
}

class _PublicShelf extends ConsumerWidget {
  const _PublicShelf({required this.profile, required this.type});

  final UserProfile profile;
  final MediaType? type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMe = ref.watch(socialRepositoryProvider).currentUid == profile.uid;
    return ref
        .watch(publicShelfProvider(profile.uid))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => LoadingFailure(
            message: 'The public shelf could not be loaded.',
            onRetry: () => ref.invalidate(publicShelfProvider(profile.uid)),
          ),
          data: (entries) {
            final shown = type == null
                ? entries
                : entries.where((e) => e.type == type).toList();
            if (shown.isEmpty) {
              return EmptyState(
                title: entries.isEmpty
                    ? 'No public items yet'
                    : 'No public ${type!.plural.toLowerCase()}',
                message: isMe
                    ? 'Set an item\'s visibility to Public to show it here.'
                    : '${profile.displayName} has not shared anything here yet.',
                icon: Icons.public_off_rounded,
              );
            }
            return Column(
              children: [
                for (final entry in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: PublicEntryTile(entry: entry),
                  ),
              ],
            );
          },
        );
  }
}

enum FollowListKind { followers, following }

/// Followers or following of one user.
class FollowListScreen extends ConsumerWidget {
  const FollowListScreen({super.key, required this.uid, required this.kind});

  final String uid;
  final FollowListKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = kind == FollowListKind.followers
        ? followersProvider(uid)
        : followingProvider(uid);
    final me = ref.watch(socialRepositoryProvider).currentUid;
    final title = kind == FollowListKind.followers ? 'Followers' : 'Following';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ref
            .watch(provider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => LoadingFailure(
                message: 'This list could not be loaded. Check your internet connection.',
                onRetry: () => ref.invalidate(provider),
              ),
              data: (people) => people.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: EmptyState(
                        title: kind == FollowListKind.followers
                            ? 'No followers yet'
                            : 'Not following anyone yet',
                        message: 'Find people from Search → People.',
                        actionLabel: 'Find people',
                        onAction: () => context.push('/search?scope=people'),
                        icon: Icons.people_outline_rounded,
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: people.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) => UserTile(
                        profile: people[index],
                        isMe: people[index].uid == me,
                      ),
                    ),
            ),
      ),
    );
  }
}
