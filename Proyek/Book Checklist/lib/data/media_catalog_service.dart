import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/media_entry.dart';

class MediaSearchResult {
  const MediaSearchResult({
    required this.title,
    this.externalId,
    this.creator = '',
    this.genre = '',
    this.imageUrl = '',
    this.releaseYear,
    this.totalPages = 0,
    this.durationMinutes = 0,
    this.synopsis = '',
    this.totalSeasons = 0,
    this.totalEpisodes = 0,
  });

  final String title;
  final int? externalId;
  final String creator;
  final String genre;
  final String imageUrl;
  final int? releaseYear;
  final int totalPages;
  final int durationMinutes;
  final String synopsis;
  final int totalSeasons;
  final int totalEpisodes;

  MediaSearchResult copyWith({
    String? imageUrl,
    String? creator,
    String? genre,
    String? synopsis,
    int? releaseYear,
    int? durationMinutes,
    int? totalSeasons,
    int? totalEpisodes,
  }) => MediaSearchResult(
    title: title,
    externalId: externalId,
    creator: creator ?? this.creator,
    genre: genre ?? this.genre,
    imageUrl: imageUrl ?? this.imageUrl,
    releaseYear: releaseYear ?? this.releaseYear,
    totalPages: totalPages,
    durationMinutes: durationMinutes ?? this.durationMinutes,
    synopsis: synopsis ?? this.synopsis,
    totalSeasons: totalSeasons ?? this.totalSeasons,
    totalEpisodes: totalEpisodes ?? this.totalEpisodes,
  );
}

class MediaCatalogException implements Exception {
  const MediaCatalogException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// A user-facing message for any error thrown while talking to the catalog.
String catalogErrorMessage(Object error) => switch (error) {
  MediaCatalogException(:final message) => message,
  TimeoutException() =>
    'Catalog request timed out. Please check your internet connection.',
  _ => 'Unable to reach the catalog. Please check your internet connection.',
};

class MediaCatalogService {
  MediaCatalogService({
    http.Client? client,
    String? tmdbApiKey,
    this.requestTimeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _tmdbApiKey = tmdbApiKey ?? const String.fromEnvironment('TMDB_API_KEY');

  final http.Client _client;
  final String _tmdbApiKey;

  /// Maximum time to wait for a single catalog request before giving up, so
  /// the UI never shows an endless loading indicator on a dead connection.
  final Duration requestTimeout;

  Future<List<MediaSearchResult>> search(MediaType type, String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      throw ArgumentError.value(query, 'query', 'Must not be empty');
    }

    return _guard(
      () => switch (type) {
        MediaType.book => _searchBooks(trimmedQuery),
        MediaType.movie => _searchMovies(trimmedQuery),
        MediaType.series => _searchSeries(trimmedQuery),
      },
    );
  }

  /// Converts unexpected payload shapes (missing fields, wrong types) into a
  /// [MediaCatalogException] so the UI can always show a friendly message
  /// instead of a raw parsing error.
  static Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on MediaCatalogException {
      rethrow;
    } on FormatException {
      throw const MediaCatalogException(
        'The catalog sent data we could not read. Please try again later.',
      );
    } on TypeError {
      throw const MediaCatalogException(
        'The catalog sent data we could not read. Please try again later.',
      );
    }
  }

  Future<MediaSearchResult> loadSeriesDetails(MediaSearchResult result) {
    final id = result.externalId;
    if (id == null) {
      throw ArgumentError.value(result, 'result', 'Series ID is missing');
    }
    return _guard(() => _loadSeriesDetails(result, id));
  }

  Future<MediaSearchResult> _loadSeriesDetails(
    MediaSearchResult result,
    int id,
  ) async {
    final episodes = _objectList(
      await _getJson(Uri.https('api.tvmaze.com', '/shows/$id/episodes')),
    );
    final seasonNumbers = episodes
        .map((episode) => _integer(episode['season']))
        .where((season) => season > 0);

    return result.copyWith(
      totalSeasons: seasonNumbers.fold<int>(
        0,
        (maximum, season) => season > maximum ? season : maximum,
      ),
      totalEpisodes: episodes
          .where((episode) => _integer(episode['season']) > 0)
          .length,
    );
  }

  Future<MediaSearchResult> loadMovieDetails(MediaSearchResult result) {
    final id = result.externalId;
    if (id == null) {
      throw ArgumentError.value(result, 'result', 'Movie ID is missing');
    }
    return _guard(() => _loadMovieDetails(result, id));
  }

  Future<MediaSearchResult> _loadMovieDetails(
    MediaSearchResult result,
    int id,
  ) async {
    final data = _object(
      await _getJson(
        Uri.https('api.themoviedb.org', '/3/movie/$id', {
          'api_key': _tmdbApiKey,
          'append_to_response': 'credits',
          'language': 'en-US',
        }),
      ),
    );
    final directors = _objectList(_objectOrEmpty(data['credits'])['crew'])
        .where((person) => _string(person['job']) == 'Director')
        .map((person) => _string(person['name']))
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    final genres = _objectList(data['genres'])
        .map((genre) => _string(genre['name']))
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    final posterPath = _string(data['poster_path']);
    final backdropPath = _string(data['backdrop_path']);

    return result.copyWith(
      creator: directors.isEmpty ? null : directors.join(', '),
      genre: genres.isEmpty ? null : genres.join(', '),
      imageUrl: posterPath.isNotEmpty
          ? 'https://image.tmdb.org/t/p/w500$posterPath'
          : backdropPath.isNotEmpty
          ? 'https://image.tmdb.org/t/p/w780$backdropPath'
          : null,
      releaseYear: _year(data['release_date']),
      durationMinutes: _integer(data['runtime']),
      synopsis: _string(data['overview']).isEmpty
          ? null
          : _string(data['overview']),
    );
  }

  Future<List<MediaSearchResult>> _searchBooks(String query) async {
    final data = _object(
      await _getJson(
        Uri.https('openlibrary.org', '/search.json', {
          'title': query,
          'limit': '10',
          'fields': 'title,author_name,subject,first_publish_year,number_of_pages_median,cover_i,first_sentence',
        }),
      ),
    );
    return _parseItems(_objectList(data['docs']), (item) {
      final coverId = _integer(item['cover_i']);
      final firstSentence = _stringList(item['first_sentence']);
      return MediaSearchResult(
        title: _requiredString(item['title'], 'Book title'),
        creator: _stringList(item['author_name']).join(', '),
        genre: _stringList(item['subject']).take(3).join(', '),
        imageUrl: coverId == 0
            ? ''
            : 'https://covers.openlibrary.org/b/id/$coverId-M.jpg',
        releaseYear: _integer(item['first_publish_year']) == 0
            ? null
            : _integer(item['first_publish_year']),
        totalPages: _integer(item['number_of_pages_median']),
        synopsis: firstSentence.isEmpty ? '' : firstSentence.first,
      );
    });
  }

  Future<MediaSearchResult> searchBookByIsbn(String isbn) {
    final normalized = normalizeIsbn(isbn);
    if (normalized == null) {
      throw ArgumentError.value(
        isbn,
        'isbn',
        'Must be a valid ISBN-10 or ISBN-13',
      );
    }
    return _guard(() => _searchBookByIsbn(normalized));
  }

  Future<MediaSearchResult> _searchBookByIsbn(String normalized) async {
    final data = _object(
      await _getJson(
        Uri.https('openlibrary.org', '/search.json', {
          'isbn': normalized,
          'limit': '1',
          'fields': 'title,author_name,subject,first_publish_year,number_of_pages_median,cover_i,first_sentence',
        }),
      ),
    );
    final books = _objectList(data['docs']);
    if (books.isEmpty) {
      throw const MediaCatalogException('No book was found for this ISBN.');
    }
    final item = books.first;
    final coverId = _integer(item['cover_i']);
    final firstSentence = _stringList(item['first_sentence']);
    return MediaSearchResult(
      title: _requiredString(item['title'], 'Book title'),
      creator: _stringList(item['author_name']).join(', '),
      genre: _stringList(item['subject']).take(3).join(', '),
      imageUrl: coverId == 0
          ? ''
          : 'https://covers.openlibrary.org/b/id/$coverId-M.jpg',
      releaseYear: _integer(item['first_publish_year']) == 0
          ? null
          : _integer(item['first_publish_year']),
      totalPages: _integer(item['number_of_pages_median']),
      synopsis: firstSentence.isEmpty ? '' : firstSentence.first,
    );
  }

  static String? normalizeIsbn(String raw) {
    final isbn = raw.replaceAll(RegExp(r'[-\s]'), '').toUpperCase();
    if (RegExp(r'^\d{9}[\dX]$').hasMatch(isbn)) {
      final checksum = List.generate(10, (index) {
        final digit = isbn[index] == 'X' ? 10 : int.parse(isbn[index]);
        return digit * (10 - index);
      }).reduce((a, b) => a + b);
      return checksum % 11 == 0 ? isbn : null;
    }
    if (RegExp(r'^\d{13}$').hasMatch(isbn)) {
      final checksum = List.generate(13, (index) {
        final digit = int.parse(isbn[index]);
        return digit * (index.isEven ? 1 : 3);
      }).reduce((a, b) => a + b);
      return checksum % 10 == 0 ? isbn : null;
    }
    return null;
  }

  Future<List<MediaSearchResult>> _searchMovies(String query) async {
    if (_tmdbApiKey.isEmpty) return _searchMoviesOnWikipedia(query);

    try {
      final results = await _searchMoviesOnTmdb(query);
      if (results.isEmpty) return await _searchMoviesOnWikipedia(query);
      return results;
    } on MediaCatalogException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) rethrow;
      return await _searchMoviesOnWikipedia(query);
    } on http.ClientException {
      return await _searchMoviesOnWikipedia(query);
    } on TimeoutException {
      return await _searchMoviesOnWikipedia(query);
    } catch (_) {
      return await _searchMoviesOnWikipedia(query);
    }
  }

  Future<List<MediaSearchResult>> _searchMoviesOnTmdb(String query) async {
    final data = _object(
      await _getJson(
        Uri.https('api.themoviedb.org', '/3/search/movie', {
          'api_key': _tmdbApiKey,
          'query': query,
          'include_adult': 'false',
          'language': 'en-US',
        }),
      ),
    );
    return _parseItems(_objectList(data['results']), (item) {
      final posterPath = _string(item['poster_path']);
      final backdropPath = _string(item['backdrop_path']);
      final genres = _integerList(item['genre_ids'])
          .map((id) => _tmdbGenreNames[id])
          .whereType<String>()
          .toList(growable: false);
      return MediaSearchResult(
        externalId: _requiredInteger(item['id'], 'Movie ID'),
        title: _requiredString(item['title'], 'Movie title'),
        genre: genres.join(', '),
        imageUrl: posterPath.isNotEmpty
            ? 'https://image.tmdb.org/t/p/w500$posterPath'
            : backdropPath.isNotEmpty
            ? 'https://image.tmdb.org/t/p/w780$backdropPath'
            : '',
        releaseYear: _year(item['release_date']),
        synopsis: _string(item['overview']),
      );
    });
  }

  Future<List<MediaSearchResult>> _searchMoviesOnWikipedia(String query) async {
    final data = _object(
      await _getJson(
        Uri.https('en.wikipedia.org', '/w/api.php', {
          'action': 'query',
          'generator': 'search',
          'gsrsearch': '$query film',
          'gsrlimit': '10',
          'prop': 'pageimages|extracts',
          'exintro': '1',
          'explaintext': '1',
          'piprop': 'thumbnail',
          'pithumbsize': '300',
          'format': 'json',
          'redirects': '1',
          'origin': '*',
        }),
      ),
    );
    final pages = data['query'] == null
        ? const <Map<String, Object?>>[]
        : _objectValues(_object(data['query'])['pages']);
    return pages
        .where(
          (page) => _isMoviePage(
            _string(page['title']),
            query,
            _string(page['extract']),
          ),
        )
        .toList()
        .map((item) {
          final title = _string(item['title']);
          final synopsis = _string(item['extract']);
          return MediaSearchResult(
            title: _displayMovieTitle(title),
            creator: _movieDirector(synopsis),
            imageUrl: _secureImageUrl(
              _objectOrEmpty(item['thumbnail'])['source'],
            ),
            releaseYear: _year(synopsis),
            synopsis: synopsis,
          );
        })
        .toList(growable: false);
  }

  Future<List<MediaSearchResult>> _searchSeries(String query) async {
    final data = _objectList(
      await _getJson(
        Uri.https('api.tvmaze.com', '/search/shows', {'q': query}),
      ),
    );
    return _parseItems(data, (item) {
      final show = _object(item['show']);
      final image = show['image'] == null
          ? const <String, Object?>{}
          : _object(show['image']);
      return MediaSearchResult(
        externalId: _requiredInteger(show['id'], 'Series ID'),
        title: _requiredString(show['name'], 'Series title'),
        genre: _stringList(show['genres']).join(', '),
        imageUrl: _secureImageUrl(image['original'] ?? image['medium']),
        releaseYear: _year(show['premiered']),
        durationMinutes: _integer(show['runtime']),
        synopsis: _plainText(_string(show['summary'])),
      );
    });
  }

  Future<Object?> _getJson(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw MediaCatalogException(
          'Catalog request failed (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
      return jsonDecode(response.body);
    } on TimeoutException {
      throw const MediaCatalogException(
        'Catalog request timed out. Please check your internet connection.',
      );
    } on http.ClientException {
      throw const MediaCatalogException(
        'Unable to reach catalog. Please check your internet connection.',
      );
    } on FormatException {
      throw const MediaCatalogException(
        'Catalog returned an invalid response format.',
      );
    } on Exception catch (error) {
      if (error is MediaCatalogException) rethrow;
      throw MediaCatalogException('Catalog request failed: $error');
    }
  }

  void close() => _client.close();

  static List<T> _parseItems<T>(
    List<Map<String, Object?>> items,
    T Function(Map<String, Object?> item) parse,
  ) {
    final parsed = <T>[];
    Object? firstError;
    for (final item in items) {
      try {
        parsed.add(parse(item));
      } on FormatException catch (error) {
        firstError ??= error;
      } on TypeError catch (error) {
        firstError ??= error;
      }
    }
    if (parsed.isEmpty && firstError != null) {
      throw firstError;
    }
    return List.unmodifiable(parsed);
  }

  static Map<String, Object?> _object(Object? value) {
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException('Catalog returned an invalid object.');
  }

  static List<Map<String, Object?>> _objectList(Object? value) {
    if (value == null) return const [];
    if (value is! List) {
      throw const FormatException('Catalog returned an invalid result list.');
    }
    return value.map(_object).toList(growable: false);
  }

  static List<Map<String, Object?>> _objectValues(Object? value) {
    if (value is! Map) {
      throw const FormatException('Catalog returned an invalid result map.');
    }
    return value.values.map(_object).toList(growable: false);
  }

  static Map<String, Object?> _objectOrEmpty(Object? value) =>
      value == null ? const <String, Object?>{} : _object(value);

  static List<String> _stringList(Object? value) {
    if (value == null) return const [];
    if (value is! List) {
      throw const FormatException('Catalog returned an invalid text list.');
    }
    return value.whereType<String>().toList(growable: false);
  }

  static String _requiredString(Object? value, String field) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    throw FormatException('Catalog result is missing $field.');
  }

  static int _requiredInteger(Object? value, String field) {
    if (value is int) return value;
    throw FormatException('Catalog result is missing $field.');
  }

  static String _string(Object? value) => value is String ? value.trim() : '';

  static int _integer(Object? value) => value is num ? value.toInt() : 0;

  static List<int> _integerList(Object? value) {
    if (value == null) return const [];
    if (value is! List) {
      throw const FormatException('Catalog returned an invalid number list.');
    }
    return value.whereType<num>().map((number) => number.toInt()).toList();
  }

  static bool _isMoviePage(String title, String query, String synopsis) {
    if (RegExp(
      r'\bmay refer to\b|\bcan refer to\b',
      caseSensitive: false,
    ).hasMatch(synopsis)) {
      return false;
    }
    final cleanTitle = _displayMovieTitle(title);
    final normalizedTitle = cleanTitle.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    );
    final normalizedQuery = query.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    );
    return normalizedTitle == normalizedQuery ||
        RegExp(
          r'\(\d{4} film\)|\(film\)',
          caseSensitive: false,
        ).hasMatch(title);
  }

  static String _displayMovieTitle(String title) =>
      title.replaceFirst(RegExp(r'\s+\(film\)$', caseSensitive: false), '');

  static String _movieDirector(String synopsis) {
    final match = RegExp(
      r'\bdirected by ([^,.]+)',
      caseSensitive: false,
    ).firstMatch(synopsis);
    return match?.group(1)?.trim() ?? '';
  }

  static int? _year(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'\b\d{4}\b').firstMatch(value);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  static String _secureImageUrl(Object? value) {
    if (value is! String || value.isEmpty) return '';
    final uri = Uri.tryParse(value);
    return uri != null && uri.scheme == 'http'
        ? uri.replace(scheme: 'https').toString()
        : value;
  }

  static String _plainText(String html) => html
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static const _tmdbGenreNames = <int, String>{
    12: 'Adventure',
    14: 'Fantasy',
    16: 'Animation',
    18: 'Drama',
    27: 'Horror',
    28: 'Action',
    35: 'Comedy',
    36: 'History',
    37: 'Western',
    53: 'Thriller',
    80: 'Crime',
    99: 'Documentary',
    10402: 'Music',
    10749: 'Romance',
    10751: 'Family',
    10752: 'War',
    10770: 'TV Movie',
    878: 'Science Fiction',
    9648: 'Mystery',
  };
}
