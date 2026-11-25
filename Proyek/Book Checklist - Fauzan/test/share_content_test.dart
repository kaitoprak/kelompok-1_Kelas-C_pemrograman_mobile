import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/core/utils/share_content.dart';
import 'package:my_shelf/domain/media_entry.dart';

void main() {
  final entry = MediaEntry(
    type: MediaType.book,
    title: 'The Hobbit',
    creator: 'J. R. R. Tolkien',
    releaseYear: 1937,
    genre: 'Fantasy',
    synopsis: 'A hobbit goes on an adventure.',
    notes: 'Private note',
    pagesRead: 42,
    totalPages: 300,
    status: MediaStatus.currentlyReading,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  test(
    'media sharing includes public details but no private notes or progress',
    () {
      final text = mediaShareText(entry);

      expect(text, contains('The Hobbit'));
      expect(text, contains('J. R. R. Tolkien'));
      expect(text, contains('A hobbit goes on an adventure.'));
      expect(text, isNot(contains('Private note')));
      expect(text, isNot(contains('42 of 300')));
    },
  );

  test('shelf summary shares only counts', () {
    final text = shelfSummaryShareText([entry]);

    expect(text, contains('1 books'));
    expect(text, contains('0 movies'));
    expect(text, contains('0 series'));
    expect(text, isNot(contains('The Hobbit')));
  });
}
