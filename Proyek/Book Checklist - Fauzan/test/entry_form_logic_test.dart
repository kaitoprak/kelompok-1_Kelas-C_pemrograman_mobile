import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/features/edit_entry/entry_form_logic.dart';

void main() {
  final now = DateTime(2026, 11, 25, 12);

  EntryFormValues values({
    MediaType type = MediaType.book,
    MediaStatus status = MediaStatus.wantToRead,
    MediaEntry? original,
    DateTime? startedAt,
    DateTime? completedAt,
  }) => EntryFormValues(
    type: type,
    original: original,
    title: '  Dune  ',
    creator: ' Frank Herbert ',
    year: '1965',
    totalPages: '412',
    pagesRead: '10',
    duration: '155',
    seasons: '3',
    episodes: '24',
    currentSeason: '0',
    currentEpisode: '7',
    status: status,
    rating: 4.5,
    notes: ' note ',
    startedAt: startedAt,
    completedAt: completedAt,
  );

  group('EntryFormRules', () {
    test('optionalNumberError', () {
      expect(EntryFormRules.optionalNumberError(''), isNull);
      expect(EntryFormRules.optionalNumberError('12'), isNull);
      expect(EntryFormRules.optionalNumberError('x'), 'Enter a valid number');
      expect(
        EntryFormRules.optionalNumberError('-1'),
        'Negative values are not allowed',
      );
      expect(
        EntryFormRules.optionalNumberError('0', min: 1),
        'Must be at least 1',
      );
      expect(
        EntryFormRules.optionalNumberError('600', max: 500),
        'Must be 500 or less',
      );
    });

    test('preSaveProblem checks dates, their order and the rating', () {
      expect(EntryFormRules.preSaveProblem(now: now), isNull);
      expect(
        EntryFormRules.preSaveProblem(startedAt: DateTime(2027), now: now),
        'Started date cannot be in the future',
      );
      expect(
        EntryFormRules.preSaveProblem(
          startedAt: DateTime(2026, 5),
          completedAt: DateTime(2026, 4),
          now: now,
        ),
        EntryFormRules.finishedBeforeStarted,
      );
      expect(
        EntryFormRules.preSaveProblem(rating: 5.5, now: now),
        'Rating must be between 0 and 5',
      );
      expect(
        EntryFormRules.preSaveProblem(rating: double.nan, now: now),
        'Rating must be between 0 and 5',
      );
    });
  });

  group('assembleEntry', () {
    test('trims text and keeps only the fields of the media type', () {
      final book = assembleEntry(values(), now: now).entry!;
      expect(book.title, 'Dune');
      expect(book.creator, 'Frank Herbert');
      expect(book.notes, 'note');
      expect(book.releaseYear, 1965);
      expect(book.totalPages, 412);
      expect(book.durationMinutes, 0);
      expect(book.totalEpisodes, 0);
      expect(book.currentSeason, 1);

      final series = assembleEntry(
        values(type: MediaType.series, status: MediaStatus.watching),
        now: now,
      ).entry!;
      expect(series.totalPages, 0);
      expect(series.totalSeasons, 3);
      expect(series.currentSeason, 1, reason: 'clamped to at least 1');
      expect(series.currentEpisode, 7);
    });

    test('fills the started and finished dates from the status', () {
      final reading = assembleEntry(
        values(status: MediaStatus.currentlyReading),
        now: now,
      ).entry!;
      expect(reading.startedAt, now);
      expect(reading.completedAt, isNull);

      final done = assembleEntry(
        values(status: MediaStatus.completed),
        now: now,
      ).entry!;
      expect(done.completedAt, now);
    });

    test('keeps the id and creation date of the edited entry', () {
      final original = MediaEntry(
        id: 'e1',
        type: MediaType.book,
        title: 'Old',
        status: MediaStatus.wantToRead,
        createdAt: DateTime(2020),
        updatedAt: DateTime(2020),
      );
      final entry = assembleEntry(values(original: original), now: now).entry!;
      expect(entry.id, 'e1');
      expect(entry.createdAt, DateTime(2020));
      expect(entry.updatedAt, now);
    });

    test('rejects a finished date before the started date', () {
      final result = assembleEntry(
        values(
          status: MediaStatus.completed,
          startedAt: DateTime(2026, 6),
          completedAt: DateTime(2026, 5),
        ),
        now: now,
      );
      expect(result.entry, isNull);
      expect(result.problem, EntryFormRules.finishedBeforeStarted);
    });
  });
}
