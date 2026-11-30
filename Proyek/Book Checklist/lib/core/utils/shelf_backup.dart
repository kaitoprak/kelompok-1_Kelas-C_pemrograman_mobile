import 'dart:convert';

import '../../domain/media_entry.dart';

class BackupImportPlan {
  const BackupImportPlan({
    required this.entriesToImport,
    required this.duplicateCount,
    required this.skippedCount,
  });

  final List<MediaEntry> entriesToImport;
  final int duplicateCount;
  final int skippedCount;
}

/// Parses an exported MyShelf JSON backup and filters out items already present
/// in [existing] (matched by media type, normalized title, and creator).
BackupImportPlan parseShelfBackupJson(
  String raw, {
  List<MediaEntry> existing = const [],
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw const FormatException('Paste your exported MyShelf JSON backup.');
  }

  final decoded = jsonDecode(trimmed);
  final List<Object?> rawEntries;
  if (decoded is Map && decoded['entries'] is List) {
    rawEntries = List<Object?>.from(decoded['entries'] as List);
  } else if (decoded is List) {
    rawEntries = List<Object?>.from(decoded);
  } else {
    throw const FormatException(
      'This does not look like a valid MyShelf backup.',
    );
  }

  final existingKeys = existing.map(_dedupeKey).toSet();
  final toImport = <MediaEntry>[];
  var duplicateCount = 0;
  var skippedCount = 0;

  for (final item in rawEntries) {
    if (item is! Map) {
      skippedCount++;
      continue;
    }
    try {
      final parsed = MediaEntry.fromMap(Map<String, Object?>.from(item));
      if (parsed.title.trim().isEmpty) {
        skippedCount++;
        continue;
      }
      final cleaned = MediaEntry(
        type: parsed.type,
        title: parsed.title.trim(),
        creator: parsed.creator.trim(),
        imageUrl: parsed.imageUrl.trim(),
        genre: parsed.genre.trim(),
        releaseYear: parsed.releaseYear,
        totalPages: parsed.totalPages,
        pagesRead: parsed.pagesRead,
        durationMinutes: parsed.durationMinutes,
        synopsis: parsed.synopsis.trim(),
        totalSeasons: parsed.totalSeasons,
        totalEpisodes: parsed.totalEpisodes,
        currentSeason: parsed.currentSeason,
        currentEpisode: parsed.currentEpisode,
        status: parsed.status,
        rating: parsed.rating,
        notes: parsed.notes.trim(),
        visibility: parsed.visibility,
        startedAt: parsed.startedAt,
        completedAt: parsed.completedAt,
        createdAt: parsed.createdAt,
        updatedAt: parsed.updatedAt,
      );
      final key = _dedupeKey(cleaned);
      if (existingKeys.contains(key)) {
        duplicateCount++;
        continue;
      }
      existingKeys.add(key);
      toImport.add(cleaned);
    } catch (_) {
      skippedCount++;
    }
  }

  if (toImport.isEmpty && duplicateCount == 0 && rawEntries.isNotEmpty) {
    throw const FormatException(
      'No valid shelf entries were found in this backup.',
    );
  }

  return BackupImportPlan(
    entriesToImport: List.unmodifiable(toImport),
    duplicateCount: duplicateCount,
    skippedCount: skippedCount,
  );
}

String _dedupeKey(MediaEntry entry) =>
    '${entry.type.name}|${entry.title.trim().toLowerCase()}|${entry.creator.trim().toLowerCase()}';
