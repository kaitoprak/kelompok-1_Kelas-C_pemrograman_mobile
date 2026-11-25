import 'package:flutter/material.dart';

import '../../domain/media_entry.dart';

/// Validation rules of the add/edit entry form, free of widgets so they can
/// be tested directly.
abstract final class EntryFormRules {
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

  /// An optional whole number: empty is fine, otherwise 0 or more and
  /// within [min]..[max].
  static String? optionalNumberError(String? value, {int? min, int? max}) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = int.tryParse(value.trim());
    if (parsed == null) return 'Enter a valid number';
    if (parsed < 0) return 'Negative values are not allowed';
    if (min != null && parsed < min) return 'Must be at least $min';
    if (max != null && parsed > max) return 'Must be $max or less';
    return null;
  }

  /// A count typed in a field; empty or invalid counts as 0.
  static int count(String text) => int.tryParse(text.trim()) ?? 0;

  /// The first problem that blocks saving (dates and rating), or null. Field
  /// validators run before this.
  static String? preSaveProblem({
    DateTime? startedAt,
    DateTime? completedAt,
    double? rating,
    DateTime? now,
  }) {
    final dateProblem =
        dateError(startedAt, 'Started', now: now) ??
        dateError(completedAt, 'Finished', now: now);
    if (dateProblem != null) return dateProblem;
    if (startedAt != null &&
        completedAt != null &&
        completedAt.isBefore(startedAt)) {
      return finishedBeforeStarted;
    }
    if (rating != null && (rating.isNaN || rating < 0 || rating > 5)) {
      return 'Rating must be between 0 and 5';
    }
    return null;
  }

  static const finishedBeforeStarted =
      'Finished date cannot be before started date';
}

/// Everything the form collected, as typed.
class EntryFormValues {
  const EntryFormValues({
    required this.type,
    this.original,
    required this.title,
    this.creator = '',
    this.imagePath,
    this.imageUrl = '',
    this.genre = '',
    this.year = '',
    this.totalPages = '',
    this.pagesRead = '',
    this.duration = '',
    this.synopsis = '',
    this.seasons = '',
    this.episodes = '',
    this.currentSeason = '',
    this.currentEpisode = '',
    required this.status,
    this.rating,
    this.notes = '',
    this.visibility = MediaVisibility.private,
    this.startedAt,
    this.completedAt,
  });

  final MediaType type;

  /// The entry being edited, or null for a new one.
  final MediaEntry? original;
  final String title;
  final String creator;
  final String? imagePath;
  final String imageUrl;
  final String genre;
  final String year;
  final String totalPages;
  final String pagesRead;
  final String duration;
  final String synopsis;
  final String seasons;
  final String episodes;
  final String currentSeason;
  final String currentEpisode;
  final MediaStatus status;
  final double? rating;
  final String notes;
  final MediaVisibility visibility;
  final DateTime? startedAt;
  final DateTime? completedAt;
}

/// Turns the form into a [MediaEntry], or explains why it cannot be saved.
///
/// Fills in the obvious dates: "started" when the status is in progress and
/// no date was picked, "finished" when it is completed. Fields that do not
/// apply to the media type are reset.
({MediaEntry? entry, String? problem}) assembleEntry(
  EntryFormValues values, {
  required DateTime now,
}) {
  final type = values.type;
  final count = EntryFormRules.count;
  final inProgress =
      values.status == MediaStatus.currentlyReading ||
      values.status == MediaStatus.watching;
  final started = values.startedAt ?? (inProgress ? now : null);
  final completed = values.status == MediaStatus.completed
      ? (values.completedAt ??
            (started != null && started.isAfter(now) ? started : now))
      : values.completedAt;
  if (started != null && completed != null && completed.isBefore(started)) {
    return (entry: null, problem: EntryFormRules.finishedBeforeStarted);
  }
  final entry = MediaEntry(
    id: values.original?.id,
    type: type,
    title: values.title.trim(),
    creator: values.creator.trim(),
    imagePath: values.imagePath,
    imageUrl: values.imageUrl.trim(),
    genre: values.genre.trim(),
    releaseYear: int.tryParse(values.year.trim()),
    totalPages: type == MediaType.book ? count(values.totalPages) : 0,
    pagesRead: type == MediaType.book ? count(values.pagesRead) : 0,
    durationMinutes: type == MediaType.movie ? count(values.duration) : 0,
    synopsis: values.synopsis.trim(),
    totalSeasons: type == MediaType.series ? count(values.seasons) : 0,
    totalEpisodes: type == MediaType.series ? count(values.episodes) : 0,
    currentSeason: type == MediaType.series
        ? count(values.currentSeason).clamp(1, 999)
        : 1,
    currentEpisode: type == MediaType.series ? count(values.currentEpisode) : 0,
    status: values.status,
    rating: values.rating,
    notes: values.notes.trim(),
    visibility: values.visibility,
    startedAt: started,
    completedAt: completed,
    createdAt: values.original?.createdAt ?? now,
    updatedAt: now,
  );
  return (entry: entry, problem: null);
}
