import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../core/utils/error_messages.dart';
import '../core/utils/image_storage.dart';
import '../core/widgets/glass_widgets.dart';
import '../core/widgets/media_cover.dart';
import '../core/widgets/rating_stars.dart';
import '../data/media_catalog_service.dart';
import '../domain/media_entry.dart';
import '../providers/app_providers.dart';
import '../providers/social_providers.dart';
import 'barcode_scanner_screen.dart';

class EditEntryScreen extends ConsumerStatefulWidget {
  const EditEntryScreen({super.key, required this.type, this.entry});

  final MediaType type;
  final MediaEntry? entry;

  static final firstAllowedDate = DateTime(1900);

  /// Started/finished dates record something that already happened, so they
  /// may not lie in the future (or before 1900).
  static String? dateError(DateTime? date, String label, {DateTime? now}) {
    if (date == null) return null;
    final today = DateUtils.dateOnly(now ?? DateTime.now());
    if (DateUtils.dateOnly(date).isAfter(today)) {
      return '$label date cannot be in the future';
    }
    if (date.isBefore(firstAllowedDate)) {
      return '$label date must be in 1900 or later';
    }
    return null;
  }

  @override
  ConsumerState<EditEntryScreen> createState() => _EditEntryScreenState();
}

class _EditEntryScreenState extends ConsumerState<EditEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _creator;
  late final TextEditingController _imageUrl;
  late final TextEditingController _genre;
  late final TextEditingController _year;
  late final TextEditingController _totalPages;
  late final TextEditingController _pagesRead;
  late final TextEditingController _duration;
  late final TextEditingController _synopsis;
  late final TextEditingController _seasons;
  late final TextEditingController _episodes;
  late final TextEditingController _currentSeason;
  late final TextEditingController _currentEpisode;
  late final TextEditingController _notes;
  late MediaStatus _status;
  late MediaVisibility _visibility;
  double? _ratingValue;
  String? _imagePath;
  DateTime? _startedAt;
  DateTime? _completedAt;
  bool _saving = false;
  bool _allowPop = false;
  bool _loadingIsbn = false;
  bool _searching = false;
  bool _catalogSearchCompleted = false;
  String? _catalogSearchError;
  List<MediaSearchResult> _catalogResults = const [];
  Timer? _catalogSearchDebounce;
  Timer? _imageUrlDebounce;
  int _catalogSearchGeneration = 0;
  String _previewImageUrl = '';
  late final String _initialFingerprint;

  MediaEntry? get _entry => widget.entry;

  /// An entry pre-filled from the catalog has no id yet: it is still new.
  bool get _isNew => _entry?.id == null;

  String _currentFingerprint() => [
    _title.text.trim(),
    _creator.text.trim(),
    _imageUrl.text.trim(),
    _genre.text.trim(),
    _year.text.trim(),
    _totalPages.text.trim(),
    _pagesRead.text.trim(),
    _duration.text.trim(),
    _synopsis.text.trim(),
    _seasons.text.trim(),
    _episodes.text.trim(),
    _currentSeason.text.trim(),
    _currentEpisode.text.trim(),
    _notes.text.trim(),
    _status.name,
    _visibility.name,
    _ratingValue?.toString() ?? '',
    _imagePath ?? '',
    _startedAt?.millisecondsSinceEpoch.toString() ?? '',
    _completedAt?.millisecondsSinceEpoch.toString() ?? '',
  ].join('\u0000');

  bool get _hasUnsavedChanges => _currentFingerprint() != _initialFingerprint;

  Future<void> _handleClose() async {
    if (_saving || !_hasUnsavedChanges) {
      if (mounted) context.pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your unsaved changes will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep editing'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _allowPop = true);
      context.pop();
    }
  }

  @override
  void initState() {
    super.initState();
    final entry = _entry;
    _title = TextEditingController(text: entry?.title ?? '');
    _creator = TextEditingController(text: entry?.creator ?? '');
    _imageUrl = TextEditingController(text: entry?.imageUrl ?? '');
    _genre = TextEditingController(text: entry?.genre ?? '');
    _year = TextEditingController(text: entry?.releaseYear?.toString() ?? '');
    _totalPages = TextEditingController(
      text: entry == null || entry.totalPages == 0 ? '' : '${entry.totalPages}',
    );
    _pagesRead = TextEditingController(
      text: entry == null || entry.pagesRead == 0 ? '' : '${entry.pagesRead}',
    );
    _duration = TextEditingController(
      text: entry == null || entry.durationMinutes == 0
          ? ''
          : '${entry.durationMinutes}',
    );
    _synopsis = TextEditingController(text: entry?.synopsis ?? '');
    _seasons = TextEditingController(
      text: entry == null || entry.totalSeasons == 0
          ? ''
          : '${entry.totalSeasons}',
    );
    _episodes = TextEditingController(
      text: entry == null || entry.totalEpisodes == 0
          ? ''
          : '${entry.totalEpisodes}',
    );
    _currentSeason = TextEditingController(
      text: '${entry?.currentSeason ?? 1}',
    );
    _currentEpisode = TextEditingController(
      text: entry == null || entry.currentEpisode == 0
          ? ''
          : '${entry.currentEpisode}',
    );
    _ratingValue = entry?.rating;
    _notes = TextEditingController(text: entry?.notes ?? '');
    _status = entry?.status ?? statusesFor(widget.type).first;
    _visibility = entry?.visibility ?? MediaVisibility.private;
    _imagePath = entry?.imagePath;
    _previewImageUrl = _validPreviewUrl(_imageUrl.text);
    _startedAt = entry?.startedAt;
    _completedAt = entry?.completedAt;
    _initialFingerprint = _currentFingerprint();
  }

  @override
  void dispose() {
    _catalogSearchDebounce?.cancel();
    _imageUrlDebounce?.cancel();
    _catalogSearchGeneration++;
    for (final controller in [
      _title,
      _creator,
      _imageUrl,
      _genre,
      _year,
      _totalPages,
      _pagesRead,
      _duration,
      _synopsis,
      _seasons,
      _episodes,
      _currentSeason,
      _currentEpisode,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  int _number(TextEditingController controller) =>
      int.tryParse(controller.text.trim()) ?? 0;

  String? _optionalNumber(String? value, {int? min, int? max}) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = int.tryParse(value.trim());
    if (parsed == null) return 'Enter a valid number';
    if (parsed < 0) return 'Negative values are not allowed';
    if (min != null && parsed < min) return 'Must be at least $min';
    if (max != null && parsed > max) return 'Must be $max or less';
    return null;
  }

  Future<void> _pickCover() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 900,
      );
      if (image == null || !mounted) return;
      final bytes = await image.readAsBytes();
      final filename = 'cover_${DateTime.now().microsecondsSinceEpoch}.jpg';
      final destination = await persistCover(
        bytes,
        filename,
        mimeType: image.mimeType ?? 'image/jpeg',
      );
      if (mounted) setState(() => _imagePath = destination);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(error, action: 'Could not add image'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _scanIsbn() async {
    final isbn = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (isbn == null || !mounted) return;
    setState(() {
      _loadingIsbn = true;
      _catalogSearchError = null;
    });
    try {
      final result = await ref
          .read(mediaCatalogProvider)
          .searchBookByIsbn(isbn);
      if (!mounted) return;
      _applyCatalogResult(result);
      setState(() => _catalogSearchCompleted = false);
    } catch (error) {
      if (mounted) {
        setState(() => _catalogSearchError = catalogErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _loadingIsbn = false);
    }
  }

  Future<DateTime?> _chooseDate(DateTime? current) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = current == null || current.isAfter(today)
        ? today
        : current.isBefore(EditEntryScreen.firstAllowedDate)
        ? EditEntryScreen.firstAllowedDate
        : current;
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: EditEntryScreen.firstAllowedDate,
      lastDate: today,
    );
  }

  Future<void> _pickStartedDate() async {
    final selected = await _chooseDate(_startedAt);
    if (selected != null && mounted) setState(() => _startedAt = selected);
  }

  Future<void> _pickCompletedDate() async {
    final selected = await _chooseDate(_completedAt);
    if (selected != null && mounted) setState(() => _completedAt = selected);
  }

  void _onTitleChanged(String value) {
    _catalogSearchDebounce?.cancel();
    final generation = ++_catalogSearchGeneration;
    final query = value.trim();
    setState(() {
      _searching = false;
      _catalogSearchCompleted = false;
      _catalogSearchError = null;
      _catalogResults = const [];
    });
    if (query.length < 2) return;

    _catalogSearchDebounce = Timer(const Duration(milliseconds: 450), () {
      _searchCatalog(query, generation);
    });
  }

  Future<void> _searchCatalog(String query, int generation) async {
    if (!mounted || generation != _catalogSearchGeneration) return;
    setState(() {
      _searching = true;
      _catalogSearchError = null;
    });
    try {
      final results = await ref
          .read(mediaCatalogProvider)
          .search(widget.type, query);
      if (!mounted || generation != _catalogSearchGeneration) return;
      setState(() {
        _catalogResults = results;
        _catalogSearchCompleted = true;
      });
    } catch (error) {
      if (!mounted || generation != _catalogSearchGeneration) return;
      setState(() {
        _catalogSearchError = catalogErrorMessage(error);
        _catalogSearchCompleted = true;
      });
    } finally {
      if (mounted && generation == _catalogSearchGeneration) {
        setState(() => _searching = false);
      }
    }
  }

  void _retryCatalogSearch() {
    _catalogSearchDebounce?.cancel();
    final query = _title.text.trim();
    if (query.length < 2) return;
    _searchCatalog(query, ++_catalogSearchGeneration);
  }

  Future<void> _selectCatalogResult(MediaSearchResult result) async {
    _catalogSearchDebounce?.cancel();
    final generation = ++_catalogSearchGeneration;
    setState(() {
      _catalogResults = const [];
      _catalogSearchCompleted = false;
      _catalogSearchError = null;
      _searching = false;
    });
    _applyCatalogResult(result);

    if (widget.type == MediaType.movie && result.externalId != null) {
      try {
        final details = await ref
            .read(mediaCatalogProvider)
            .loadMovieDetails(result);
        if (!mounted || generation != _catalogSearchGeneration) return;
        setState(() {
          _creator.text = details.creator;
          _genre.text = details.genre;
          _year.text = details.releaseYear?.toString() ?? '';
          _imageUrl.text = details.imageUrl;
          _previewImageUrl = _validPreviewUrl(details.imageUrl);
          _duration.text = _countText(details.durationMinutes);
          _synopsis.text = details.synopsis;
        });
      } catch (error) {
        if (mounted && generation == _catalogSearchGeneration) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Movie details were filled, but director and runtime could not be loaded. ${catalogErrorMessage(error)}',
              ),
            ),
          );
        }
      }
      return;
    }

    if (widget.type != MediaType.series || result.externalId == null) return;
    try {
      final details = await ref
          .read(mediaCatalogProvider)
          .loadSeriesDetails(result);
      if (!mounted || generation != _catalogSearchGeneration) return;
      setState(() {
        _seasons.text = _countText(details.totalSeasons);
        _episodes.text = _countText(details.totalEpisodes);
      });
    } catch (error) {
      if (mounted && generation == _catalogSearchGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Series details were filled, but episode counts could not be loaded. ${catalogErrorMessage(error)}',
            ),
          ),
        );
      }
    }
  }

  void _applyCatalogResult(MediaSearchResult result) {
    setState(() {
      _title.text = result.title;
      _creator.text = result.creator;
      _genre.text = result.genre;
      _year.text = result.releaseYear?.toString() ?? '';
      _imageUrl.text = result.imageUrl;
      _previewImageUrl = _validPreviewUrl(result.imageUrl);
      _synopsis.text = result.synopsis;
      _totalPages.text = _countText(result.totalPages);
      _duration.text = _countText(result.durationMinutes);
      _seasons.text = _countText(result.totalSeasons);
      _episodes.text = _countText(result.totalEpisodes);
    });
  }

  Widget _catalogSuggestions(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ListTile(dense: true, title: Text('Suggestions')),
        for (
          var index = 0;
          index < _catalogResults.length && index < 5;
          index++
        ) ...[
          if (index > 0) const Divider(height: 1, indent: 16),
          _catalogResultTile(context, _catalogResults[index]),
        ],
      ],
    ),
  );

  Widget _catalogResultTile(BuildContext context, MediaSearchResult result) {
    final details = [
      if (result.creator.isNotEmpty) result.creator,
      if (result.releaseYear != null) '${result.releaseYear}',
    ].join(' · ');
    return ListTile(
      leading: const Icon(Icons.search_rounded),
      title: Text(result.title, maxLines: 1),
      subtitle: details.isEmpty ? null : Text(details, maxLines: 1),
      onTap: () {
        FocusScope.of(context).unfocus();
        _selectCatalogResult(result);
      },
    );
  }

  static String _validPreviewUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return '';
    }
    return trimmed;
  }

  void _onImageUrlChanged(String value) {
    _imageUrlDebounce?.cancel();
    _imageUrlDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      final next = _validPreviewUrl(value);
      if (next != _previewImageUrl) {
        setState(() => _previewImageUrl = next);
      }
    });
  }

  String _countText(int count) => count == 0 ? '' : '$count';

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final dateProblem =
        EditEntryScreen.dateError(_startedAt, 'Started') ??
        EditEntryScreen.dateError(_completedAt, 'Finished');
    if (dateProblem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(dateProblem)));
      return;
    }

    if (_startedAt != null &&
        _completedAt != null &&
        _completedAt!.isBefore(_startedAt!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Finished date cannot be before started date'),
        ),
      );
      return;
    }

    if (_ratingValue != null &&
        (_ratingValue! < 0 || _ratingValue! > 5 || _ratingValue!.isNaN)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rating must be between 0 and 5')),
      );
      return;
    }

    setState(() => _saving = true);
    final now = DateTime.now();
    final started =
        _startedAt ??
        ([_status].any(
              (status) =>
                  status == MediaStatus.currentlyReading ||
                  status == MediaStatus.watching,
            )
            ? now
            : null);
    final completed = _status == MediaStatus.completed
        ? (_completedAt ??
              (started != null && started.isAfter(now) ? started : now))
        : _completedAt;

    if (started != null && completed != null && completed.isBefore(started)) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Finished date cannot be before started date'),
        ),
      );
      return;
    }

    final entry = MediaEntry(
      id: _entry?.id,
      type: widget.type,
      title: _title.text.trim(),
      creator: _creator.text.trim(),
      imagePath: _imagePath,
      imageUrl: _imageUrl.text.trim(),
      genre: _genre.text.trim(),
      releaseYear: int.tryParse(_year.text.trim()),
      totalPages: widget.type == MediaType.book ? _number(_totalPages) : 0,
      pagesRead: widget.type == MediaType.book ? _number(_pagesRead) : 0,
      durationMinutes: widget.type == MediaType.movie ? _number(_duration) : 0,
      synopsis: _synopsis.text.trim(),
      totalSeasons: widget.type == MediaType.series ? _number(_seasons) : 0,
      totalEpisodes: widget.type == MediaType.series ? _number(_episodes) : 0,
      currentSeason: widget.type == MediaType.series
          ? _number(_currentSeason).clamp(1, 999)
          : 1,
      currentEpisode: widget.type == MediaType.series
          ? _number(_currentEpisode)
          : 0,
      status: _status,
      rating: _ratingValue,
      notes: _notes.text.trim(),
      visibility: _visibility,
      startedAt: started,
      completedAt: completed,
      createdAt: _entry?.createdAt ?? now,
      updatedAt: now,
    );

    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final uid = ref.read(authStateProvider).asData?.value?.uid;
    final affectsPublicShelf =
        entry.visibility == MediaVisibility.public ||
        _entry?.visibility == MediaVisibility.public;
    final saveFuture = ref.read(mediaEntriesProvider.notifier).save(entry);
    final successMessage = _isNew
        ? '${widget.type.label} added to your shelf'
        : 'Changes saved';
    context.pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Saving to your shelf…')),
    );
    unawaited(
      saveFuture
          .then<void>((_) {
            if (affectsPublicShelf && uid != null) {
              container.invalidate(publicShelfProvider(uid));
            }
            if (messenger.mounted) {
              messenger.hideCurrentSnackBar();
              messenger.showSnackBar(SnackBar(content: Text(successMessage)));
            }
          })
          .catchError((Object error) {
            if (messenger.mounted) {
              messenger.hideCurrentSnackBar();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    friendlyErrorMessage(error, action: 'Could not save'),
                  ),
                ),
              );
            }
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBook = widget.type == MediaType.book;
    final isMovie = widget.type == MediaType.movie;
    final title = _isNew
        ? 'Add ${widget.type.label.toLowerCase()}'
        : 'Edit ${widget.type.label.toLowerCase()}';
    return PopScope(
      canPop: _allowPop || _saving || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleClose();
      },
      child: GlassBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: GlassAppBar(
            title: Text(title),
            leading: IconButton(
              onPressed: _handleClose,
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Close',
            ),
            actions: [
              TextButton(
                onPressed: _saving ? null : _save,
                child: const Text('Save'),
              ),
              const SizedBox(width: 8),
            ],
          ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          // A Column (not a ListView) keeps each field's state when the
          // catalog suggestions/error card above it appear or disappear;
          // ListView matches children by index and would rebuild them,
          // silently dropping their validation errors.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionLabel(context, 'The basics'),
                const SizedBox(height: 12),
                if (isBook)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field(
                          _title,
                          'Title',
                          required: true,
                          textCapitalization: TextCapitalization.words,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter a title';
                            }
                            if (value.trim().length > 250) {
                              return 'Title must be 250 characters or less';
                            }
                            return null;
                          },
                          onChanged: _entry == null ? _onTitleChanged : null,
                        ),
                      ),
                      if (_entry == null) ...[
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Scan ISBN barcode',
                          onPressed: _loadingIsbn ? null : _scanIsbn,
                          icon: _loadingIsbn
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.qr_code_scanner_rounded),
                        ),
                      ],
                    ],
                  )
                else
                  _field(
                    _title,
                    'Title',
                    required: true,
                    textCapitalization: TextCapitalization.words,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter a title';
                      }
                      if (value.trim().length > 250) {
                        return 'Title must be 250 characters or less';
                      }
                      return null;
                    },
                    onChanged: _entry == null ? _onTitleChanged : null,
                  ),
                if (_entry == null) ...[
                  if (_searching)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(),
                    ),
                  if (_catalogResults.isNotEmpty) _catalogSuggestions(context),
                  if (_catalogSearchError case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Card(
                        color: Theme.of(context).colorScheme.errorContainer
                            .withValues(alpha: 0.35),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.error
                                .withValues(alpha: 0.4),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.wifi_off_rounded,
                                size: 20,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  error,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onErrorContainer,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              TextButton(
                                onPressed: _retryCatalogSearch,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_catalogSearchCompleted &&
                      !_searching &&
                      _catalogResults.isEmpty &&
                      _catalogSearchError == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Card(
                        elevation: 0,
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.search_off_rounded, size: 20),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'No matching titles found in catalog. You can still enter details manually.',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                _field(
                  _creator,
                  isBook ? 'Author' : 'Director / creator',
                  validator: (value) {
                    if (value != null && value.trim().length > 250) {
                      return 'Name must be 250 characters or less';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _field(
                        _genre,
                        'Genre',
                        validator: (value) {
                          if (value != null && value.trim().length > 100) {
                            return 'Genre must be 100 characters or less';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(
                        _year,
                        'Release year',
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                        ],
                        validator: (value) => _optionalNumber(
                          value,
                          min: 1800,
                          max: DateTime.now().year + 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _sectionLabel(context, 'Cover or poster'),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MediaCover(
                      type: widget.type,
                      imagePath: _imagePath,
                      imageUrl: _previewImageUrl,
                      width: 76,
                      height: 100,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _pickCover,
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Choose from photos'),
                            ),
                          ),
                          if (_imagePath != null) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () =>
                                    setState(() => _imagePath = null),
                                icon: const Icon(Icons.delete_outline_rounded),
                                label: const Text('Remove photo'),
                              ),
                            ),
                            Text(
                              'Saved on this device only. Paste an image URL to sync across devices or public shelves.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          _field(
                            _imageUrl,
                            'Or paste an image URL',
                            keyboardType: TextInputType.url,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return null;
                              }
                              final uri = Uri.tryParse(value.trim());
                              if (uri == null ||
                                  !uri.hasScheme ||
                                  (uri.scheme != 'http' &&
                                      uri.scheme != 'https') ||
                                  uri.host.isEmpty) {
                                return 'Enter a valid URL (http or https)';
                              }
                              return null;
                            },
                            onChanged: _onImageUrlChanged,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _sectionLabel(context, 'Your tracking'),
                const SizedBox(height: 12),
                DropdownButtonFormField<MediaVisibility>(
                  initialValue: _visibility,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Visibility'),
                  items: const [
                    DropdownMenuItem(
                      value: MediaVisibility.private,
                      child: Text(
                        'Private — only you',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: MediaVisibility.public,
                      child: Text(
                        'Public — share basic details',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  onChanged: (visibility) {
                    if (visibility != null) {
                      setState(() => _visibility = visibility);
                    }
                  },
                ),
                if (_visibility == MediaVisibility.public) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Notes, rating, and progress stay private.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<MediaStatus>(
                  initialValue: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: statusesFor(widget.type)
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(
                            status.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (status) {
                    if (status != null) setState(() => _status = status);
                  },
                ),
                const SizedBox(height: 12),
                if (isBook) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field(
                          _totalPages,
                          'Total pages',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                          ],
                          validator: (value) {
                            final error = _optionalNumber(
                              value,
                              min: 1,
                              max: 99999,
                            );
                            if (error != null) return error;
                            if (value != null && value.trim().isNotEmpty) {
                              final total = int.tryParse(value.trim()) ?? 0;
                              final read =
                                  int.tryParse(_pagesRead.text.trim()) ?? 0;
                              if (read > 0 && total < read) {
                                return 'Total cannot be less than pages read';
                              }
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field(
                          _pagesRead,
                          'Pages read',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                          ],
                          validator: (value) {
                            final error = _optionalNumber(
                              value,
                              min: 0,
                              max: 99999,
                            );
                            if (error != null) return error;
                            final read = int.tryParse(value?.trim() ?? '') ?? 0;
                            final total =
                                int.tryParse(_totalPages.text.trim()) ?? 0;
                            return total > 0 && read > total
                                ? 'Cannot exceed total pages'
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                ] else if (isMovie) ...[
                  _field(
                    _duration,
                    'Duration in minutes',
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                    ],
                    validator: (value) =>
                        _optionalNumber(value, min: 1, max: 5000),
                  ),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field(
                          _seasons,
                          'Total seasons',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                          ],
                          validator: (value) {
                            final error = _optionalNumber(
                              value,
                              min: 1,
                              max: 500,
                            );
                            if (error != null) return error;
                            if (value != null && value.trim().isNotEmpty) {
                              final total = int.tryParse(value.trim()) ?? 0;
                              final current =
                                  int.tryParse(_currentSeason.text.trim()) ?? 1;
                              if (total > 0 && current > total) {
                                return 'Total seasons cannot be less than current season';
                              }
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field(
                          _episodes,
                          'Total episodes',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                          ],
                          validator: (value) {
                            final error = _optionalNumber(
                              value,
                              min: 1,
                              max: 100000,
                            );
                            if (error != null) return error;
                            if (value != null && value.trim().isNotEmpty) {
                              final total = int.tryParse(value.trim()) ?? 0;
                              final watched =
                                  int.tryParse(_currentEpisode.text.trim()) ??
                                  0;
                              if (total > 0 && watched > total) {
                                return 'Total episodes cannot be less than watched episodes';
                              }
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field(
                          _currentSeason,
                          'Current season',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                          ],
                          validator: (value) {
                            final error = _optionalNumber(
                              value,
                              min: 1,
                              max: 500,
                            );
                            if (error != null) return error;
                            final current =
                                int.tryParse(value?.trim() ?? '') ?? 1;
                            final total =
                                int.tryParse(_seasons.text.trim()) ?? 0;
                            return total > 0 && current > total
                                ? 'Cannot exceed total seasons'
                                : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field(
                          _currentEpisode,
                          'Episode watched',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[-\d]')),
                          ],
                          validator: (value) {
                            final error = _optionalNumber(
                              value,
                              min: 0,
                              max: 100000,
                            );
                            if (error != null) return error;
                            final watched =
                                int.tryParse(value?.trim() ?? '') ?? 0;
                            final total =
                                int.tryParse(_episodes.text.trim()) ?? 0;
                            return total > 0 && watched > total
                                ? 'Cannot exceed total episodes'
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Your rating',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                RatingStars(
                  rating: _ratingValue,
                  iconSize: 28,
                  showValue: true,
                  onChanged: (rating) => setState(() => _ratingValue = rating),
                ),
                const SizedBox(height: 22),
                _sectionLabel(context, 'Dates & notes'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _dateButton(
                        'Started',
                        _startedAt,
                        _pickStartedDate,
                        onClear: _startedAt == null
                            ? null
                            : () => setState(() => _startedAt = null),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dateButton(
                        'Finished',
                        _completedAt,
                        _pickCompletedDate,
                        onClear: _completedAt == null
                            ? null
                            : () => setState(() => _completedAt = null),
                      ),
                    ),
                  ],
                ),
                if (_startedAt != null &&
                    _completedAt != null &&
                    _completedAt!.isBefore(_startedAt!))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Finished date cannot be before started date',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                _field(
                  _synopsis,
                  'Synopsis',
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 12),
                _field(
                  _notes,
                  'Personal notes',
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text(_saving ? 'Saving…' : 'Save to shelf'),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) => Text(
    text.toUpperCase(),
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      letterSpacing: 1.1,
      fontWeight: FontWeight.w800,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) => TextFormField(
    controller: controller,
    maxLines: maxLines,
    keyboardType: keyboardType,
    textCapitalization: textCapitalization,
    inputFormatters: inputFormatters,
    onChanged: onChanged,
    validator:
        validator ??
        (required
            ? (value) => value == null || value.trim().isEmpty
                  ? 'Please enter a title'
                  : null
            : null),
    decoration: InputDecoration(
      labelText: label,
      suffixText: required ? '*' : null,
      alignLabelWithHint: maxLines > 1,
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

  Widget _dateButton(
    String label,
    DateTime? date,
    VoidCallback onPressed, {
    VoidCallback? onClear,
  }) => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.calendar_month_rounded, size: 18),
          label: Text(
            date == null
                ? label
                : '$label · ${date.day} ${_months[date.month - 1]} ${date.year}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      if (date != null && onClear != null) ...[
        const SizedBox(width: 4),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Clear $label date',
          onPressed: onClear,
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      ],
    ],
  );
}
