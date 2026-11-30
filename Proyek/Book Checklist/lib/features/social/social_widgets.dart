import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_widgets.dart';
import '../../core/widgets/media_cover.dart';
import '../../core/widgets/shelf_widgets.dart';
import '../../data/social_repository.dart';
import '../../domain/media_entry.dart';
import '../../domain/social_models.dart';
import '../../providers/app_providers.dart';
import '../../providers/social_providers.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.profile, this.radius = 22});

  final UserProfile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ShelfColors.primaryBlue, ShelfColors.secondaryViolet],
        ),
      ),
      child: CircleAvatar(
        radius: radius - 2,
        backgroundColor: scheme.surface,
        child: Text(
          profile.initial,
          style: TextStyle(
            color: scheme.primary,
            fontWeight: FontWeight.w800,
            fontSize: radius * .78,
          ),
        ),
      ),
    );
  }
}

/// A row for one person; opens their profile.
class UserTile extends StatelessWidget {
  const UserTile({super.key, required this.profile, this.isMe = false});

  final UserProfile profile;
  final bool isMe;

  @override
  Widget build(BuildContext context) => GlassCard(
    child: ListTile(
      leading: UserAvatar(profile: profile),
      title: Text(
        isMe ? '${profile.displayName} (you)' : profile.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(profile.handle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => context.push('/user/${profile.uid}'),
    ),
  );
}

/// One shared shelf item. Tapping shows its details and "Add to my shelf".
class PublicEntryTile extends StatelessWidget {
  const PublicEntryTile({super.key, required this.entry, this.owner});

  final PublicMediaEntry entry;

  /// Shown as "Shared by …" (used in the feed).
  final UserProfile? owner;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final details = [
      if (entry.creator.isNotEmpty) entry.creator,
      if (entry.releaseYear != null) '${entry.releaseYear}',
    ].join(' · ');
    return GlassCard(
      onTap: () => showPublicEntrySheet(context, entry, owner: owner),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          MediaCover(
            type: entry.type,
            imageUrl: entry.imageUrl,
            width: 54,
            height: 72,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 7),
                Text(
                  owner == null
                      ? entry.type.label
                      : '${entry.type.label} · shared by ${owner!.handle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

Future<void> showPublicEntrySheet(
  BuildContext context,
  PublicMediaEntry entry, {
  UserProfile? owner,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheetContext) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MediaCover(
                type: entry.type,
                imageUrl: entry.imageUrl,
                width: 76,
                height: 104,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: Theme.of(sheetContext).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        entry.type.label,
                        if (entry.creator.isNotEmpty) entry.creator,
                        if (entry.releaseYear != null) '${entry.releaseYear}',
                        if (entry.genre.isNotEmpty) entry.genre,
                      ].join(' · '),
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                    if (owner != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Shared by ${owner.displayName} (${owner.handle})',
                        style: Theme.of(sheetContext).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (entry.synopsis.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(entry.synopsis, maxLines: 8, overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              context.push(
                '/entry/new/${entry.type.name}',
                extra: entry.toNewEntry(),
              );
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add to my shelf'),
          ),
        ],
      ),
    ),
  ),
);

/// Lets the signed-in user create or edit their public profile.
/// Returns the saved profile, or null when cancelled.
Future<UserProfile?> showProfileEditor(
  BuildContext context, {
  UserProfile? current,
  String suggestedName = '',
}) => showDialog<UserProfile>(
  context: context,
  builder: (_) =>
      _ProfileEditorDialog(current: current, suggestedName: suggestedName),
);

class _ProfileEditorDialog extends ConsumerStatefulWidget {
  const _ProfileEditorDialog({this.current, required this.suggestedName});

  final UserProfile? current;
  final String suggestedName;

  @override
  ConsumerState<_ProfileEditorDialog> createState() =>
      _ProfileEditorDialogState();
}

class _ProfileEditorDialogState extends ConsumerState<_ProfileEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _username = TextEditingController(
    text: widget.current?.username ?? '',
  );
  late final _displayName = TextEditingController(
    text: widget.current?.displayName ?? widget.suggestedName,
  );
  bool _saving = false;
  String? _usernameTaken;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _usernameTaken = null;
      _error = null;
    });
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(socialRepositoryProvider)
          .saveProfile(
            username: _username.text,
            displayName: _displayName.text,
          );
      ref
        ..invalidate(myProfileProvider)
        ..invalidate(userProfileProvider(saved.uid));
      try {
        await ref.read(profileNameProvider.notifier).setName(saved.displayName);
      } catch (_) {
        // Best-effort sync with auth/local display name.
      }
      if (mounted) Navigator.of(context).pop(saved);
    } on UsernameTakenException catch (error) {
      if (!mounted) return;
      setState(() => _usernameTaken = error.toString());
      _formKey.currentState!.validate();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not save your profile. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.current == null ? 'Create your profile' : 'Edit your profile',
    ),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Friends find you by username. Only items you mark as Public '
            'are visible to others.',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _username,
            autofocus: true,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Username',
              prefixText: '@',
              helperText: 'Letters, numbers, and underscores',
            ),
            validator: (value) =>
                usernameError(normalizeUsername(value ?? '')) ?? _usernameTaken,
            onChanged: (_) {
              if (_usernameTaken != null) setState(() => _usernameTaken = null);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _displayName,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Display name'),
            validator: (value) => (value ?? '').trim().length > 40
                ? 'Use 40 characters or fewer'
                : null,
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Save'),
      ),
    ],
  );
}

/// "Friends" card in the Profile tab.
class ProfileSocialSection extends ConsumerWidget {
  const ProfileSocialSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider);
    final name = ref.watch(profileNameProvider).asData?.value ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading('Friends'),
        const SizedBox(height: 10),
        profile.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (_, _) => Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_off_rounded),
              title: const Text('Friends are unavailable right now'),
              subtitle: const Text('Check your internet connection.'),
              trailing: TextButton(
                onPressed: () => ref.invalidate(myProfileProvider),
                child: const Text('Retry'),
              ),
            ),
          ),
          data: (me) => me == null
              ? Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_add_alt_1_rounded),
                    title: const Text('Create your public profile'),
                    subtitle: const Text(
                      'Pick a username so friends can find and follow you.',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () =>
                        showProfileEditor(context, suggestedName: name),
                  ),
                )
              : _MySocialCard(profile: me),
        ),
      ],
    );
  }
}

class _MySocialCard extends ConsumerWidget {
  const _MySocialCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(followStatsProvider(profile.uid)).asData?.value;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: UserAvatar(profile: profile),
            title: Text(profile.displayName),
            subtitle: Text(profile.handle),
            trailing: IconButton(
              tooltip: 'Edit profile',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showProfileEditor(context, current: profile),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: _CountButton(
                    label: 'Followers',
                    count: stats?.followers,
                    onTap: () => context.push('/user/${profile.uid}/followers'),
                  ),
                ),
                Expanded(
                  child: _CountButton(
                    label: 'Following',
                    count: stats?.following,
                    onTap: () => context.push('/user/${profile.uid}/following'),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: const Text('My public shelf'),
            subtitle: const Text('What others see on your profile'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/user/${profile.uid}'),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.person_search_rounded),
            title: const Text('Find people'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/search?scope=people'),
          ),
        ],
      ),
    );
  }
}

class _CountButton extends StatelessWidget {
  const _CountButton({required this.label, this.count, required this.onTap});

  final String label;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(ShelfRadius.card),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Text(
            count?.toString() ?? '–',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

/// "From people you follow" on Home. Hidden unless there is something to show.
class FollowingFeedSection extends ConsumerWidget {
  const FollowingFeedSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(followingFeedProvider).asData?.value ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeading('From people you follow'),
          const SizedBox(height: 10),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PublicEntryTile(entry: item.entry, owner: item.owner),
            ),
        ],
      ),
    );
  }
}

/// Media-type filter for a public shelf ("All" when null).
class MediaTypeFilter extends StatelessWidget {
  const MediaTypeFilter({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final MediaType? selected;
  final ValueChanged<MediaType?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final type in <MediaType?>[null, ...MediaType.values])
        FilterChip(
          label: Text(type == null ? 'All' : type.plural),
          selected: selected == type,
          showCheckmark: false,
          onSelected: (_) => onChanged(type),
        ),
    ],
  );
}
