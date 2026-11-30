import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/glass_widgets.dart';
import '../core/widgets/media_cover.dart';
import '../core/widgets/rating_stars.dart';
import '../core/widgets/shelf_widgets.dart';
import '../core/utils/error_messages.dart';
import '../core/utils/share_content.dart';
import '../domain/media_entry.dart';
import '../providers/app_providers.dart';
import '../providers/social_providers.dart';

class EntryDetailScreen extends ConsumerWidget {
  const EntryDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(mediaEntriesProvider);
    return entries.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => Scaffold(
        body: LoadingFailure(
          message: 'Your shelf could not be opened.',
          onRetry: () => ref.read(mediaEntriesProvider.notifier).refresh(),
        ),
      ),
      data: (items) {
        final matches = items.where((entry) => entry.id == id);
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              title: 'This item is gone',
              message: 'It may have been removed from your shelf.',
            ),
          );
        }
        final entry = matches.first;
        return _DetailView(entry: entry);
      },
    );
  }
}

class _DetailView extends ConsumerWidget {
  const _DetailView({required this.entry});

  final MediaEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final tint = ShelfColors.mediaAccent(
      entry.type,
      Theme.of(context).brightness,
    );
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: GlassAppBar(
          title: Text(entry.type.label),
          actions: [
            IconButton(
              tooltip: 'Share ${entry.title}',
              onPressed: () => SharePlus.instance.share(
                ShareParams(text: mediaShareText(entry)),
              ),
              icon: const Icon(Icons.share_outlined),
            ),
            IconButton(
              tooltip: 'Edit ${entry.title}',
              onPressed: () =>
                  context.push('/entry/new/${entry.type.name}', extra: entry),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'More options',
              onPressed: () => _showMenu(context, ref),
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                sliver: SliverList.list(
                  children: [
                    Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: tint.withValues(alpha: .32),
                              blurRadius: 34,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: MediaCover(
                          type: entry.type,
                          imagePath: entry.imagePath,
                          imageUrl: entry.imageUrl,
                          width: 176,
                          height: 232,
                          borderRadius: 20,
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  Text(
                    entry.title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800, height: 1.12),
                  ),
                  if (entry.creator.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      entry.creator,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Tag(label: entry.status.label, color: tint),
                      _Tag(
                        label: entry.visibility == MediaVisibility.public
                            ? 'Public'
                            : 'Private',
                        icon: entry.visibility == MediaVisibility.public
                            ? Icons.public_rounded
                            : Icons.lock_outline_rounded,
                        color: entry.visibility == MediaVisibility.public
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      if (entry.genre.isNotEmpty)
                        _Tag(
                          label: entry.genre,
                          color: scheme.onSurfaceVariant,
                        ),
                      if (entry.releaseYear != null)
                        _Tag(
                          label: '${entry.releaseYear}',
                          color: scheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                  if (entry.rating != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        RatingStars(
                          rating: entry.rating,
                          iconSize: 20,
                          showValue: true,
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (entry.type != MediaType.movie)
                    _ProgressCard(
                      entry: entry,
                      tint: tint,
                      onQuickIncrement:
                          entry.type == MediaType.series &&
                              entry.status != MediaStatus.completed
                          ? () => _saveProgress(
                              context,
                              ref,
                              progress: entry.currentEpisode + 1,
                              season: entry.currentSeason,
                            )
                          : null,
                      onUpdate: entry.status != MediaStatus.completed
                          ? () => _updateProgress(context, ref)
                          : null,
                    ),
                  if (entry.type != MediaType.movie) const SizedBox(height: 14),
                  if (entry.synopsis.isNotEmpty) ...[
                    _InfoCard(
                      title: 'Synopsis',
                      child: Text(
                        entry.synopsis,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(height: 1.5),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (entry.notes.isNotEmpty) ...[
                    _InfoCard(
                      title: 'Your notes',
                      child: Text(
                        entry.notes,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(height: 1.5),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _InfoCard(
                    title: 'Details',
                    child: Wrap(
                      spacing: 24,
                      runSpacing: 14,
                      children: [
                        if (entry.type == MediaType.book &&
                            entry.totalPages > 0)
                          _detailValue(
                            context,
                            'Length',
                            '${entry.totalPages} pages',
                          ),
                        if (entry.type == MediaType.movie &&
                            entry.durationMinutes > 0)
                          _detailValue(
                            context,
                            'Runtime',
                            '${entry.durationMinutes} min',
                          ),
                        if (entry.type == MediaType.series &&
                            entry.totalSeasons > 0)
                          _detailValue(
                            context,
                            'Seasons',
                            '${entry.totalSeasons}',
                          ),
                        if (entry.type == MediaType.series &&
                            entry.totalEpisodes > 0)
                          _detailValue(
                            context,
                            'Episodes',
                            '${entry.totalEpisodes}',
                          ),
                        if (entry.startedAt != null)
                          _detailValue(
                            context,
                            'Started',
                            _date(entry.startedAt!),
                          ),
                        if (entry.completedAt != null)
                          _detailValue(
                            context,
                            'Finished',
                            _date(entry.completedAt!),
                          ),
                        _detailValue(context, 'Added', _date(entry.createdAt)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (entry.status != MediaStatus.completed)
                    FilledButton.icon(
                      onPressed: () => _markComplete(context, ref),
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: Text(
                        entry.type == MediaType.book
                            ? 'Mark as read'
                            : entry.type == MediaType.movie
                            ? 'Mark as watched'
                            : 'Mark series complete',
                      ),
                    ),
                  if (entry.type != MediaType.movie &&
                      entry.status != MediaStatus.completed) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _updateProgress(context, ref),
                      icon: const Icon(Icons.trending_up_rounded),
                      label: Text(
                        entry.type == MediaType.book
                            ? 'Update pages read'
                            : 'Update episode',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Future<void> _markComplete(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final updated = entry.copyWith(
      status: MediaStatus.completed,
      pagesRead: entry.type == MediaType.book
          ? entry.totalPages
          : entry.pagesRead,
      currentEpisode: entry.type == MediaType.series
          ? entry.totalEpisodes
          : entry.currentEpisode,
      currentSeason: entry.type == MediaType.series && entry.totalSeasons > 0
          ? entry.totalSeasons
          : entry.currentSeason,
      completedAt: now,
      startedAt: entry.startedAt ?? now,
      updatedAt: now,
    );
    try {
      await ref.read(mediaEntriesProvider.notifier).save(updated);
    } catch (error) {
      if (!context.mounted) return;
      _showActionError(context, 'Could not mark item as complete', error);
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Marked as completed')));
    }
  }

  Future<void> _updateProgress(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<({int progress, int? season})>(
      context: context,
      builder: (_) => _ProgressUpdateDialog(entry: entry),
    );
    if (result == null || !context.mounted) return;
    await _saveProgress(
      context,
      ref,
      progress: result.progress,
      season: result.season,
    );
  }

  Future<void> _saveProgress(
    BuildContext context,
    WidgetRef ref, {
    required int progress,
    int? season,
  }) async {
    final isBook = entry.type == MediaType.book;
    final max = isBook ? entry.totalPages : entry.totalEpisodes;
    if (progress < 0 || (max > 0 && progress > max)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Enter a value from 0 to $max')));
      return;
    }
    final nextSeason = season ?? entry.currentSeason;
    if (!isBook &&
        (nextSeason < 1 ||
            (entry.totalSeasons > 0 && nextSeason > entry.totalSeasons))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            entry.totalSeasons > 0
                ? 'Enter a season from 1 to ${entry.totalSeasons}'
                : 'Season must be at least 1',
          ),
        ),
      );
      return;
    }
    final now = DateTime.now();
    final updated = isBook
        ? entry.copyWith(
            pagesRead: progress,
            status: progress >= entry.totalPages && entry.totalPages > 0
                ? MediaStatus.completed
                : MediaStatus.currentlyReading,
            completedAt: progress >= entry.totalPages && entry.totalPages > 0
                ? now
                : null,
            clearCompletedAt:
                progress < entry.totalPages || entry.totalPages == 0,
            startedAt: entry.startedAt ?? now,
            updatedAt: now,
          )
        : entry.copyWith(
            currentSeason: nextSeason,
            currentEpisode: progress,
            status: progress >= entry.totalEpisodes && entry.totalEpisodes > 0
                ? MediaStatus.completed
                : MediaStatus.watching,
            completedAt:
                progress >= entry.totalEpisodes && entry.totalEpisodes > 0
                ? now
                : null,
            clearCompletedAt:
                progress < entry.totalEpisodes || entry.totalEpisodes == 0,
            startedAt: entry.startedAt ?? now,
            updatedAt: now,
          );
    try {
      await ref.read(mediaEntriesProvider.notifier).save(updated);
    } catch (error) {
      if (!context.mounted) return;
      _showActionError(context, 'Could not update progress', error);
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Progress updated')));
    }
  }

  Future<void> _showMenu(BuildContext context, WidgetRef ref) async {
    final delete = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit details'),
              onTap: () => Navigator.pop(sheetContext, false),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                'Delete from shelf',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted || delete == null) return;
    if (!delete) {
      context.push('/entry/new/${entry.type.name}', extra: entry);
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this item?'),
        content: Text('“${entry.title}” will be removed from your shelf.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep it'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true || entry.id == null || !context.mounted) return;
    try {
      await ref.read(mediaEntriesProvider.notifier).delete(entry.id!);
      if (entry.visibility == MediaVisibility.public) {
        final uid = ref.read(authStateProvider).asData?.value?.uid;
        if (uid != null) ref.invalidate(publicShelfProvider(uid));
      }
    } catch (error) {
      if (!context.mounted) return;
      _showActionError(context, 'Could not remove item from your shelf', error);
      return;
    }
    if (context.mounted) {
      context.pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Removed from your shelf')));
    }
  }

  void _showActionError(BuildContext context, String message, Object error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(friendlyErrorMessage(error, action: message))),
    );
  }

  static Widget _detailValue(
    BuildContext context,
    String label,
    String value,
  ) => SizedBox(
    width: 124,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _date(DateTime value) =>
      '${value.day} ${_months[value.month - 1]} ${value.year}';
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(ShelfRadius.pill),
      border: Border.all(color: color.withValues(alpha: .32)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
        ],
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.entry,
    required this.tint,
    this.onQuickIncrement,
    this.onUpdate,
  });
  final MediaEntry entry;
  final Color tint;
  final VoidCallback? onQuickIncrement;
  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) => _InfoCard(
    title: 'Your progress',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                entry.progressLabel,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Text(
              '${(entry.progress * 100).round()}%',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: tint, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: LinearProgressIndicator(
            value: entry.progress,
            minHeight: 7,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
            color: tint,
          ),
        ),
        if (onQuickIncrement != null || onUpdate != null) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (onQuickIncrement != null) ...[
                FilledButton.tonalIcon(
                  onPressed: onQuickIncrement,
                  icon: const Icon(Icons.plus_one_rounded, size: 18),
                  label: const Text('Episode'),
                ),
                const SizedBox(width: 8),
              ],
              if (onUpdate != null)
                TextButton(
                  onPressed: onUpdate,
                  child: const Text('Edit progress'),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassContainer(
    enableBlur: true,
    blur: 16,
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class _ProgressUpdateDialog extends StatefulWidget {
  const _ProgressUpdateDialog({required this.entry});

  final MediaEntry entry;

  @override
  State<_ProgressUpdateDialog> createState() => _ProgressUpdateDialogState();
}

class _ProgressUpdateDialogState extends State<_ProgressUpdateDialog> {
  late final TextEditingController _controller;
  late final TextEditingController _seasonController;

  bool get _isBook => widget.entry.type == MediaType.book;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: '${_isBook ? widget.entry.pagesRead : widget.entry.currentEpisode}',
    );
    _seasonController = TextEditingController(
      text: '${widget.entry.currentSeason}',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _seasonController.dispose();
    super.dispose();
  }

  void _submit() {
    final progress = int.tryParse(_controller.text.trim());
    if (progress == null) {
      Navigator.pop(context);
      return;
    }
    final season = _isBook ? null : int.tryParse(_seasonController.text.trim());
    Navigator.pop(context, (progress: progress, season: season));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_isBook ? 'Pages read' : 'Update series progress'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_isBook) ...[
          TextField(
            controller: _seasonController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Current season',
              helperText: widget.entry.totalSeasons > 0
                  ? 'Out of ${widget.entry.totalSeasons} seasons'
                  : 'Total seasons not set',
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: _isBook ? 'Page number' : 'Episode number',
            helperText: _isBook
                ? (widget.entry.totalPages > 0
                      ? 'Out of ${widget.entry.totalPages} pages'
                      : 'Total pages not set')
                : (widget.entry.totalEpisodes > 0
                      ? 'Out of ${widget.entry.totalEpisodes} episodes'
                      : 'Total episodes not set'),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Update')),
    ],
  );
}
