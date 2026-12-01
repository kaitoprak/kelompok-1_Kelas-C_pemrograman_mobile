import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/glass_widgets.dart';
import '../core/widgets/shelf_widgets.dart';
import '../domain/media_entry.dart';
import '../providers/app_providers.dart';
import '../providers/notification_providers.dart';
import 'social/social_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(mediaEntriesProvider);
    final unreadNotifications = ref.watch(unreadNotificationCountProvider);
    final name = ref.watch(profileNameProvider).asData?.value ?? 'Reader';
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: entries.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => LoadingFailure(
            message: 'Your shelf could not be loaded.',
            onRetry: () => ref.read(mediaEntriesProvider.notifier).refresh(),
          ),
          data: (items) {
            final books = items
                .where((item) => item.type == MediaType.book)
                .toList();
            final movies = items
                .where((item) => item.type == MediaType.movie)
                .toList();
            final series = items
                .where((item) => item.type == MediaType.series)
                .toList();
            final active = items
                .where(
                  (item) =>
                      item.status == MediaStatus.currentlyReading ||
                      item.status == MediaStatus.watching,
                )
                .toList();
            final completed =
                items
                    .where((item) => item.status == MediaStatus.completed)
                    .toList()
                  ..sort(
                    (a, b) => (b.completedAt ?? b.updatedAt).compareTo(
                      a.completedAt ?? a.updatedAt,
                    ),
                  );
            final recent = [...items]
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return RefreshIndicator(
              onRefresh: () =>
                  ref.read(mediaEntriesProvider.notifier).refresh(),
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        ShelfColors.primaryBlue.withValues(
                                          alpha: .30,
                                        ),
                                        ShelfColors.secondaryViolet.withValues(
                                          alpha: .26,
                                        ),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: .22,
                                      ),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: ShelfColors.primaryBlue
                                            .withValues(alpha: .28),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.auto_stories_rounded,
                                    color: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white
                                        : Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Text(
                                  'MyShelf',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -.4,
                                      ),
                                ),
                                const Spacer(),
                                IconButton.filledTonal(
                                  onPressed: () =>
                                      context.push('/notifications'),
                                  tooltip: 'Notifications',
                                  icon: Badge.count(
                                    count: unreadNotifications,
                                    isLabelVisible: unreadNotifications > 0,
                                    child: Icon(
                                      unreadNotifications > 0
                                          ? Icons.notifications_rounded
                                          : Icons.notifications_outlined,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton.filledTonal(
                                  onPressed: () => context.push('/search'),
                                  tooltip: 'Search your shelf',
                                  icon: const Icon(Icons.search_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 28),
                            Text(
                              '$greeting, $name',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'A little progress adds up to a lot of stories.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 22),
                            _ShelfHero(
                              total: items.length,
                              active: active.length,
                              onSearch: () =>
                                  context.push('/search?autofocus=false'),
                            ),
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                StatCard(
                                  label: 'Books read',
                                  value: books
                                      .where(
                                        (e) =>
                                            e.status == MediaStatus.completed,
                                      )
                                      .length,
                                  icon: Icons.menu_book_rounded,
                                  color: ShelfColors.mediaAccent(
                                    MediaType.book,
                                    Theme.of(context).brightness,
                                  ),
                                  onTap: () => context.go('/books'),
                                ),
                                const SizedBox(width: 10),
                                StatCard(
                                  label: 'Watched',
                                  value: movies
                                      .where(
                                        (e) =>
                                            e.status == MediaStatus.completed,
                                      )
                                      .length,
                                  icon: Icons.local_movies_rounded,
                                  color: ShelfColors.mediaAccent(
                                    MediaType.movie,
                                    Theme.of(context).brightness,
                                  ),
                                  onTap: () => context.go('/movies'),
                                ),
                                const SizedBox(width: 10),
                                StatCard(
                                  label: 'Series done',
                                  value: series
                                      .where(
                                        (e) =>
                                            e.status == MediaStatus.completed,
                                      )
                                      .length,
                                  icon: Icons.live_tv_rounded,
                                  color: ShelfColors.mediaAccent(
                                    MediaType.series,
                                    Theme.of(context).brightness,
                                  ),
                                  onTap: () => context.go('/series'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 28),
                            const SectionHeading('Quick add'),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                _QuickAdd(
                                  type: MediaType.book,
                                  icon: Icons.menu_book_rounded,
                                  tint: ShelfColors.mediaAccent(
                                    MediaType.book,
                                    Theme.of(context).brightness,
                                  ),
                                  onTap: () => context.push('/entry/new/book'),
                                ),
                                const SizedBox(width: 10),
                                _QuickAdd(
                                  type: MediaType.movie,
                                  icon: Icons.local_movies_rounded,
                                  tint: ShelfColors.mediaAccent(
                                    MediaType.movie,
                                    Theme.of(context).brightness,
                                  ),
                                  onTap: () => context.push('/entry/new/movie'),
                                ),
                                const SizedBox(width: 10),
                                _QuickAdd(
                                  type: MediaType.series,
                                  icon: Icons.live_tv_rounded,
                                  tint: ShelfColors.mediaAccent(
                                    MediaType.series,
                                    Theme.of(context).brightness,
                                  ),
                                  onTap: () =>
                                      context.push('/entry/new/series'),
                                ),
                              ],
                            ),
                            const FollowingFeedSection(),
                            const SizedBox(height: 28),
                            SectionHeading(
                              'In progress',
                              actionLabel: active.isNotEmpty ? 'See all' : null,
                              onAction: () =>
                                  context.push('/search?preset=inProgress'),
                            ),
                            const SizedBox(height: 10),
                            if (active.isEmpty)
                              EmptyState(
                                title: 'Nothing in progress yet',
                                message: 'Add a book, film, or series and pick up where you left off.',
                                actionLabel: 'Add something',
                                onAction: () => _showQuickAddSheet(context),
                                icon: Icons.timelapse_rounded,
                              )
                            else
                              ...active
                                  .take(3)
                                  .map(
                                    (entry) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: EntryTile(
                                        entry: entry,
                                        compact: true,
                                      ),
                                    ),
                                  ),
                            const SizedBox(height: 20),
                            SectionHeading(
                              'Recently added',
                              actionLabel: recent.isNotEmpty ? 'Browse' : null,
                              onAction: () =>
                                  context.push('/search?preset=recentlyAdded'),
                            ),
                            const SizedBox(height: 10),
                            if (recent.isEmpty)
                              EmptyState(
                                title: 'Your shelf starts here',
                                message: 'Keep the books you want to read and the stories you want to remember in one place.',
                                actionLabel: 'Add your first item',
                                onAction: () => _showQuickAddSheet(context),
                              )
                            else
                              ...recent
                                  .take(3)
                                  .map(
                                    (entry) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: EntryTile(
                                        entry: entry,
                                        compact: true,
                                      ),
                                    ),
                                  ),
                            const SizedBox(height: 20),
                            SectionHeading(
                              'Recently completed',
                              actionLabel: completed.isNotEmpty
                                  ? 'Search history'
                                  : null,
                              onAction: () =>
                                  context.push('/search?preset=completed'),
                            ),
                            const SizedBox(height: 10),
                            if (completed.isEmpty)
                              const EmptyState(
                                title: 'Every finish is worth remembering',
                                message: 'Completed books, films, and series will collect here.',
                                icon: Icons.check_circle_outline_rounded,
                              )
                            else
                              ...completed
                                  .take(3)
                                  .map(
                                    (entry) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: EntryTile(
                                        entry: entry,
                                        compact: true,
                                      ),
                                    ),
                                  ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static Future<void> _showQuickAddSheet(BuildContext context) async {
    final selected = await showModalBottomSheet<MediaType>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'What would you like to add?',
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.menu_book_rounded,
                color: ShelfColors.mediaAccent(
                  MediaType.book,
                  Theme.of(sheetContext).brightness,
                ),
              ),
              title: const Text('Book'),
              subtitle: const Text('Track pages, author, and reading notes'),
              onTap: () => Navigator.pop(sheetContext, MediaType.book),
            ),
            ListTile(
              leading: Icon(
                Icons.local_movies_rounded,
                color: ShelfColors.mediaAccent(
                  MediaType.movie,
                  Theme.of(sheetContext).brightness,
                ),
              ),
              title: const Text('Movie'),
              subtitle: const Text('Log films you want to watch or watched'),
              onTap: () => Navigator.pop(sheetContext, MediaType.movie),
            ),
            ListTile(
              leading: Icon(
                Icons.live_tv_rounded,
                color: ShelfColors.mediaAccent(
                  MediaType.series,
                  Theme.of(sheetContext).brightness,
                ),
              ),
              title: const Text('Series'),
              subtitle: const Text('Keep track of seasons and episodes'),
              onTap: () => Navigator.pop(sheetContext, MediaType.series),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (selected != null && context.mounted) {
      context.push('/entry/new/${selected.name}');
    }
  }
}

class _ShelfHero extends StatelessWidget {
  const _ShelfHero({
    required this.total,
    required this.active,
    required this.onSearch,
  });
  final int total;
  final int active;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showIllustration = constraints.maxWidth >= 360;
        return GlassContainer(
          enableBlur: true,
          blur: 20,
          borderRadius: 24,
          padding: const EdgeInsets.all(22),
          glowColor: ShelfColors.primaryBlue,
          gradientColors: dark
              ? [
                  ShelfColors.primaryBlue.withValues(alpha: .20),
                  ShelfColors.secondaryViolet.withValues(alpha: .14),
                  Colors.white.withValues(alpha: .06),
                ]
              : [
                  ShelfColors.primaryBlue.withValues(alpha: .14),
                  ShelfColors.secondaryViolet.withValues(alpha: .08),
                  Colors.white.withValues(alpha: .88),
                ],
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR PERSONAL LIBRARY',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.35,
                        fontWeight: FontWeight.w800,
                        color: dark
                            ? ShelfColors.accentCyan
                            : Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      total == 0
                          ? 'Make room for\nyour next story.'
                          : 'Your stories,\nall in one place.',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.08,
                            letterSpacing: -.4,
                          ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      total == 0
                          ? 'Start a shelf that feels like yours.'
                          : '$total saved · $active in progress',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GlassButton(
                      onPressed: onSearch,
                      icon: Icons.search_rounded,
                      label: 'Explore shelf',
                    ),
                  ],
                ),
              ),
              if (showIllustration) const SizedBox(width: 8),
              if (showIllustration)
                SizedBox(
                  width: 86,
                  height: 116,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.rotate(
                        angle: -.18,
                        child: const _BookSpine(
                          color: ShelfColors.primaryBlue,
                          height: 93,
                          width: 53,
                        ),
                      ),
                      Transform.rotate(
                        angle: .13,
                        child: const _BookSpine(
                          color: ShelfColors.secondaryViolet,
                          height: 108,
                          width: 58,
                        ),
                      ),
                      Transform.rotate(
                        angle: .39,
                        child: const _BookSpine(
                          color: ShelfColors.accentCyan,
                          height: 82,
                          width: 50,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _BookSpine extends StatelessWidget {
  const _BookSpine({
    required this.color,
    required this.height,
    required this.width,
  });
  final Color color;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: Colors.white.withValues(alpha: .22)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .18),
          blurRadius: 16,
          offset: const Offset(4, 8),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: 2,
          height: height - 20,
          color: Colors.white.withValues(alpha: .22),
        ),
      ),
    ),
  );
}

class _QuickAdd extends StatelessWidget {
  const _QuickAdd({
    required this.type,
    required this.icon,
    required this.tint,
    required this.onTap,
  });
  final MediaType type;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: GlassCard(
      enableBlur: true,
      blur: 12,
      glowColor: tint,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: .18),
              shape: BoxShape.circle,
              border: Border.all(color: tint.withValues(alpha: .35)),
            ),
            child: Icon(icon, color: tint, size: 21),
          ),
          const SizedBox(height: 8),
          Text(
            type.label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'Add new',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}
