import '../../domain/media_entry.dart';

String mediaShareText(MediaEntry entry) {
  final details = <String>[
    if (entry.creator.isNotEmpty) entry.creator,
    if (entry.releaseYear != null) '${entry.releaseYear}',
    if (entry.genre.isNotEmpty) entry.genre,
  ];
  return [
    '${entry.type.label}: ${entry.title}',
    if (details.isNotEmpty) details.join(' · '),
    if (entry.synopsis.isNotEmpty) entry.synopsis,
    'Shared from MyShelf',
  ].join('\n');
}

String shelfSummaryShareText(List<MediaEntry> entries) {
  final books = entries.where((entry) => entry.type == MediaType.book).length;
  final movies = entries.where((entry) => entry.type == MediaType.movie).length;
  final series = entries
      .where((entry) => entry.type == MediaType.series)
      .length;
  final completed = entries
      .where((entry) => entry.status == MediaStatus.completed)
      .length;
  return [
    'MyShelf summary',
    '$books books · $movies movies · $series series',
    '$completed completed',
  ].join('\n');
}
