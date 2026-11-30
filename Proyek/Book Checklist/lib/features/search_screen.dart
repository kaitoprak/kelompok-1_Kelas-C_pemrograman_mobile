import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/glass_widgets.dart';
import '../core/widgets/media_cover.dart';
import '../core/widgets/shelf_widgets.dart';
import '../data/media_catalog_service.dart';
import '../domain/media_entry.dart';
import '../domain/social_models.dart';
import '../providers/app_providers.dart';
import '../providers/social_providers.dart';
import 'social/social_widgets.dart';

enum SearchScope { shelf, catalog, people }

enum ShelfPresetFilter { inProgress, recentlyAdded, completed }

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    this.initialScope,
    this.initialPreset,
    this.autofocus = true,
  });

  /// Tab to open on (e.g. `/search?scope=people`); defaults to My shelf.
  final SearchScope? initialScope;

  /// Optional preset filter/sort passed from Home section links.
  final ShelfPresetFilter? initialPreset;

  /// Whether the search input grabs focus immediately on open.
  final bool autofocus;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  late SearchScope _scope = widget.initialScope ?? SearchScope.shelf;
  MediaType? _type;
  MediaType _catalogType = MediaType.book;
  late MediaStatus? _status = widget.initialPreset == ShelfPresetFilter.completed
      ? MediaStatus.completed
      : null;
  late bool _inProgressOnly =
      widget.initialPreset == ShelfPresetFilter.inProgress;
  late bool _recentlyAddedFirst =
      widget.initialPreset == ShelfPresetFilter.recentlyAdded;
  String? _genre;
  String _query = '';
  bool _ratingFirst = false;

  // Catalog search state
  bool _catalogLoading = false;
  // True once a search for the current query has finished (with or without
  // results), so "No results" is only shown for queries that were really run.
  bool _catalogSearched = false;
  String? _catalogError;
  List<MediaSearchResult> _catalogResults = const [];
  Timer? _catalogDebounce;
  int _catalogGeneration = 0;
  int? _addingCatalogIndex;

  // People search state (same lifecycle as the catalog search).
  bool _peopleLoading = false;
  bool _peopleSearched = false;
  String? _peopleError;
  List<UserProfile> _peopleResults = const [];
  Timer? _peopleDebounce;
  int _peopleGeneration = 0;

  @override
  void dispose() {
    _catalogDebounce?.cancel();
    _peopleDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value.trim());
    if (_scope == SearchScope.catalog) {
      _triggerCatalogSearch();
    } else if (_scope == SearchScope.people) {
      _triggerPeopleSearch();
    }
  }

  void _resetPeopleSearch() {
    _peopleDebounce?.cancel();
    _peopleGeneration++;
    _peopleLoading = false;
    _peopleSearched = false;
    _peopleError = null;
    _peopleResults = const [];
  }

  void _triggerPeopleSearch() {
    setState(_resetPeopleSearch);
    if (normalizeUsername(_query).isEmpty) return;
    final generation = _peopleGeneration;
    _peopleDebounce = Timer(const Duration(milliseconds: 350), () {
      _performPeopleSearch(generation);
    });
  }

  Future<void> _performPeopleSearch([int? generation]) async {
    final query = normalizeUsername(_query);
    if (query.isEmpty) return;
    if (generation == null) {
      _peopleDebounce?.cancel();
      _peopleGeneration++;
    }
    final gen = generation ?? _peopleGeneration;
    if (!mounted || gen != _peopleGeneration) return;
    setState(() {
      _peopleLoading = true;
      _peopleError = null;
    });
    try {
      final results = await ref
          .read(socialRepositoryProvider)
          .searchUsers(query);
      if (!mounted || gen != _peopleGeneration) return;
      setState(() {
        _peopleResults = results;
        _peopleLoading = false;
        _peopleSearched = true;
      });
    } catch (_) {
      if (!mounted || gen != _peopleGeneration) return;
      setState(() {
        _peopleError = 'Could not search for people. Please check your internet connection.';
        _peopleLoading = false;
        _peopleSearched = true;
      });
    }
  }

  /// Cancels any pending or in-flight catalog request and clears its results.
  void _resetCatalogSearch() {
    _catalogDebounce?.cancel();
    _catalogGeneration++;
    _catalogLoading = false;
    _catalogSearched = false;
    _catalogError = null;
    _catalogResults = const [];
    _addingCatalogIndex = null;
  }

  void _triggerCatalogSearch() {
    setState(_resetCatalogSearch);
    if (_query.trim().length < 2) return;
    final generation = _catalogGeneration;
    _catalogDebounce = Timer(const Duration(milliseconds: 450), () {
      _performCatalogSearch(generation);
    });
  }

  Future<void> _performCatalogSearch([int? generation]) async {
    final query = _query.trim();
    if (query.length < 2) return;
    if (generation == null) {
      // Manual search (submit / retry): supersede any pending request.
      _catalogDebounce?.cancel();
      _catalogGeneration++;
    }
    final gen = generation ?? _catalogGeneration;
    if (!mounted || gen != _catalogGeneration) return;

    setState(() {
      _catalogLoading = true;
      _catalogError = null;
    });

    try {
      final results = await ref
          .read(mediaCatalogProvider)
          .search(_catalogType, query);
      if (!mounted || gen != _catalogGeneration) return;
      setState(() {
        _catalogResults = results;
        _catalogLoading = false;
        _catalogSearched = true;
      });
    } catch (error) {
      if (!mounted || gen != _catalogGeneration) return;
      setState(() {
        _catalogError = catalogErrorMessage(error);
        _catalogLoading = false;
        _catalogSearched = true;
      });
    }
  }

  Future<void> _addCatalogResultToShelf(
    MediaSearchResult result,
    int index,
  ) async {
    if (_addingCatalogIndex != null) return;
    final type = _catalogType;
    var detailed = result;
    if ((type == MediaType.movie || type == MediaType.series) &&
        result.externalId != null) {
      setState(() => _addingCatalogIndex = index);
      try {
        detailed = type == MediaType.movie
            ? await ref.read(mediaCatalogProvider).loadMovieDetails(result)
            : await ref.read(mediaCatalogProvider).loadSeriesDetails(result);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                type == MediaType.movie
                    ? 'Movie details were filled, but director and runtime could not be loaded. ${catalogErrorMessage(error)}'
                    : 'Series details were filled, but episode counts could not be loaded. ${catalogErrorMessage(error)}',
              ),
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _addingCatalogIndex = null);
      }
      if (!mounted) return;
    }

    final now = DateTime.now();
    final entry = MediaEntry(
      type: type,
      title: detailed.title,
      creator: detailed.creator,
      imageUrl: detailed.imageUrl,
      genre: detailed.genre,
      releaseYear: detailed.releaseYear,
      totalPages: detailed.totalPages,
      durationMinutes: detailed.durationMinutes,
      totalSeasons: detailed.totalSeasons,
      totalEpisodes: detailed.totalEpisodes,
      synopsis: detailed.synopsis,
      status: statusesFor(type).first,
      createdAt: now,
      updatedAt: now,
    );
    context.push('/entry/new/${type.name}', extra: entry);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(mediaEntriesProvider);
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const GlassAppBar(title: Text('Search')),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Column(
                  children: [
                    GlassTextField(
                      controller: _controller,
                      autofocus: widget.autofocus,
                      onChanged: _onQueryChanged,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) {
                        if (_scope == SearchScope.catalog) {
                          _performCatalogSearch();
                        } else if (_scope == SearchScope.people) {
                          _performPeopleSearch();
                        }
                      },
                      hintText: switch (_scope) {
                        SearchScope.shelf => 'Title, author, genre, or note',
                        SearchScope.catalog =>
                          'Search ${_catalogType.label.toLowerCase()} online…',
                        SearchScope.people => 'Search people by username',
                      },
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _controller.clear();
                                setState(() {
                                  _query = '';
                                  _resetCatalogSearch();
                                  _resetPeopleSearch();
                                });
                              },
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  const SizedBox(height: 10),
                  SegmentedButton<SearchScope>(
                    // Three segments: no icons, so the labels fit on phones.
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: SearchScope.shelf,
                        label: Text('My shelf'),
                      ),
                      ButtonSegment(
                        value: SearchScope.catalog,
                        label: Text('Online catalog'),
                      ),
                      ButtonSegment(
                        value: SearchScope.people,
                        label: Text('People'),
                      ),
                    ],
                    selected: {_scope},
                    onSelectionChanged: (selected) {
                      setState(() => _scope = selected.first);
                      if (_scope == SearchScope.catalog) {
                        _triggerCatalogSearch();
                      } else if (_scope == SearchScope.people) {
                        _triggerPeopleSearch();
                      }
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (_scope) {
                SearchScope.shelf => _buildShelfView(context, data),
                SearchScope.catalog => _buildCatalogView(context),
                SearchScope.people => _buildPeopleView(context),
              },
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildShelfView(
    BuildContext context,
    AsyncValue<List<MediaEntry>> data,
  ) {
    return data.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => LoadingFailure(
        message: 'Could not load your shelf. Please check your network connection and try again.',
        onRetry: () => ref.read(mediaEntriesProvider.notifier).refresh(),
      ),
      data: (entries) {
        final genres =
            entries
                .map((entry) => entry.genre.trim())
                .where((genre) => genre.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
        final statuses = entries.map((entry) => entry.status).toSet().toList()
          ..sort((a, b) => a.label.compareTo(b.label));
        final selectedStatus = statuses.contains(_status) ? _status : null;
        final selectedGenre = genres.contains(_genre) ? _genre : null;
        final results = entries.where((entry) {
          final query = _query.toLowerCase();
          final matchesText =
              query.isEmpty ||
              [
                entry.title,
                entry.creator,
                entry.genre,
                entry.synopsis,
                entry.notes,
              ].any((value) => value.toLowerCase().contains(query));
          final matchesPreset =
              !_inProgressOnly ||
              entry.status == MediaStatus.currentlyReading ||
              entry.status == MediaStatus.watching;
          return matchesText &&
              matchesPreset &&
              (_type == null || entry.type == _type) &&
              (selectedStatus == null || entry.status == selectedStatus) &&
              (selectedGenre == null || entry.genre.trim() == selectedGenre);
        }).toList();
        results.sort(
          (a, b) => _ratingFirst
              ? (b.rating ?? 0).compareTo(a.rating ?? 0)
              : _recentlyAddedFirst
              ? b.createdAt.compareTo(a.createdAt)
              : b.updatedAt.compareTo(a.updatedAt),
        );
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(
                children: [
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _TypeChip(
                          label: 'Everything',
                          selected: _type == null,
                          onTap: () => setState(() => _type = null),
                        ),
                        for (final type in MediaType.values)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: _TypeChip(
                              label: type.plural,
                              selected: _type == type,
                              onTap: () => setState(
                                () => _type = _type == type ? null : type,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<MediaStatus>(
                          initialValue: selectedStatus,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Any status'),
                            ),
                            ...statuses.map(
                              (status) => DropdownMenuItem(
                                value: status,
                                child: Text(
                                  status.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (value) => setState(() {
                            _status = value;
                            if (value != null) _inProgressOnly = false;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedGenre,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Genre',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Any genre'),
                            ),
                            ...genres.map(
                              (genre) => DropdownMenuItem(
                                value: genre,
                                child: Text(
                                  genre,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (value) => setState(() => _genre = value),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: () => setState(() {
                          _ratingFirst = !_ratingFirst;
                          if (_ratingFirst) _recentlyAddedFirst = false;
                        }),
                        tooltip: _ratingFirst
                            ? 'Sort by recently updated'
                            : 'Sort by rating',
                        icon: Icon(
                          _ratingFirst
                              ? Icons.star_rounded
                              : Icons.schedule_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${results.length} ${results.length == 1 ? 'result' : 'results'}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_inProgressOnly) ...[
                        const SizedBox(width: 8),
                        InputChip(
                          label: const Text('In progress'),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () =>
                              setState(() => _inProgressOnly = false),
                        ),
                      ],
                      if (_recentlyAddedFirst) ...[
                        const SizedBox(width: 8),
                        InputChip(
                          label: const Text('Recently added'),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () =>
                              setState(() => _recentlyAddedFirst = false),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      children: [
                        EmptyState(
                          title: entries.isEmpty
                              ? 'Your shelf is waiting'
                              : 'Nothing found on your shelf',
                          message: entries.isEmpty
                              ? 'Add your first book, film, or series to make it searchable.'
                              : (_query.isNotEmpty
                                    ? 'No items on your shelf match “$_query”. Try searching the online catalog.'
                                    : 'Try a different filter or search term.'),
                          actionLabel: entries.isEmpty
                              ? (_type != null
                                    ? 'Add a ${_type!.label.toLowerCase()}'
                                    : 'Add a book')
                              : (_query.isNotEmpty
                                    ? 'Search online catalog'
                                    : 'Clear search'),
                          actionIcon: entries.isEmpty
                              ? Icons.add_rounded
                              : (_query.isNotEmpty
                                    ? Icons.travel_explore_rounded
                                    : Icons.filter_alt_off_rounded),
                          onAction: entries.isEmpty
                              ? () => context.push(
                                  '/entry/new/${_type?.name ?? 'book'}',
                                )
                              : (_query.isNotEmpty
                                    ? () {
                                        setState(() {
                                          _scope = SearchScope.catalog;
                                          if (_type != null) {
                                            _catalogType = _type!;
                                          }
                                        });
                                        _triggerCatalogSearch();
                                      }
                                    : () {
                                        _controller.clear();
                                        setState(() {
                                          _query = '';
                                          _type = null;
                                          _status = null;
                                          _genre = null;
                                          _inProgressOnly = false;
                                          _recentlyAddedFirst = false;
                                        });
                                      }),
                          icon: Icons.manage_search_rounded,
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      itemCount: results.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          EntryTile(entry: results[index]),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPeopleView(BuildContext context) {
    Widget message(Widget child) =>
        ListView(padding: const EdgeInsets.all(24), children: [child]);

    final query = normalizeUsername(_query);
    if (query.isEmpty) {
      return message(
        const EmptyState(
          title: 'Find people',
          message:
              'Search by username to follow friends and see what they share.',
          icon: Icons.person_search_rounded,
        ),
      );
    }
    if (_peopleError case final error?) {
      return message(
        LoadingFailure(message: error, onRetry: () => _performPeopleSearch()),
      );
    }
    if (!_peopleSearched) {
      return Column(
        children: [
          if (_peopleLoading) const LinearProgressIndicator(),
          Expanded(
            child: message(
              const EmptyState(
                title: 'Searching people…',
                message: 'Looking for matching usernames.',
                icon: Icons.person_search_rounded,
              ),
            ),
          ),
        ],
      );
    }
    if (_peopleResults.isEmpty) {
      return message(
        EmptyState(
          title: 'No people found',
          message: 'Nobody has a username starting with “$query”.',
          icon: Icons.person_off_outlined,
        ),
      );
    }
    final me = ref.read(socialRepositoryProvider).currentUid;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      itemCount: _peopleResults.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) => UserTile(
        profile: _peopleResults[index],
        isMe: _peopleResults[index].uid == me,
      ),
    );
  }

  Widget _buildCatalogView(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              for (final type in MediaType.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(type.label),
                    selected: _catalogType == type,
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() => _catalogType = type);
                      if (_query.length >= 2) _triggerCatalogSearch();
                    },
                  ),
                ),
            ],
          ),
        ),
        if (_catalogLoading) const LinearProgressIndicator(),
        Expanded(child: _buildCatalogContent(context)),
      ],
    );
  }

  Widget _buildCatalogContent(BuildContext context) {
    if (_catalogError != null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          LoadingFailure(
            message: _catalogError!,
            onRetry: () => _performCatalogSearch(),
          ),
        ],
      );
    }

    if (_query.length < 2) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          EmptyState(
            title: 'Search the catalog',
            message: 'Type at least 2 characters to search Open Library, TMDB, or TVmaze.',
            icon: Icons.travel_explore_rounded,
          ),
        ],
      );
    }

    if (!_catalogSearched) {
      // Waiting for the debounce or the request itself. The service enforces
      // a timeout, so this always resolves to results or an error state.
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          EmptyState(
            title: 'Searching the catalog…',
            message: 'Looking for matching titles online.',
            icon: Icons.travel_explore_rounded,
          ),
        ],
      );
    }

    if (_catalogResults.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          EmptyState(
            title: 'No results found',
            message:
                'No ${_catalogType.label.toLowerCase()} matched “$_query” in the online catalog.',
            actionLabel: 'Add manually',
            onAction: () => context.push('/entry/new/${_catalogType.name}'),
            icon: Icons.search_off_rounded,
          ),
        ],
      );
    }

    final shelfItems =
        ref.watch(mediaEntriesProvider).asData?.value ?? const <MediaEntry>[];

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      itemCount: _catalogResults.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final result = _catalogResults[index];
        final normalizedTitle = result.title.trim().toLowerCase();
        MediaEntry? existing;
        for (final item in shelfItems) {
          if (item.type == _catalogType &&
              item.title.trim().toLowerCase() == normalizedTitle) {
            existing = item;
            break;
          }
        }
        final subtitle = [
          if (result.creator.isNotEmpty) result.creator,
          if (result.releaseYear != null) '${result.releaseYear}',
          if (result.genre.isNotEmpty) result.genre,
        ].join(' · ');

        return Card(
          color: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShelfRadius.card),
          ),
          clipBehavior: Clip.antiAlias,
          child: GlassContainer(
            enableBlur: false,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                MediaCover(
                  type: _catalogType,
                  imageUrl: result.imageUrl,
                  width: 58,
                  height: 78,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                      if (result.synopsis.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          result.synopsis,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (existing?.id != null)
                  IconButton.filledTonal(
                    tooltip: 'Already on your shelf',
                    onPressed: () => context.push('/entry/${existing!.id}'),
                    icon: Icon(
                      Icons.check_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  )
                else
                  IconButton.filledTonal(
                    tooltip: 'Add to shelf',
                    onPressed: _addingCatalogIndex != null
                        ? null
                        : () => _addCatalogResultToShelf(result, index),
                    icon: _addingCatalogIndex == index
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_rounded),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilterChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    showCheckmark: false,
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
}
