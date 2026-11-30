import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/features/library_screen.dart';
import 'package:my_shelf/features/search_screen.dart';
import 'package:my_shelf/providers/app_providers.dart';

class _MutableShelfController extends MediaEntriesController {
  _MutableShelfController(this._initial);

  final List<MediaEntry> _initial;

  @override
  Future<List<MediaEntry>> build() async => _initial;

  void replaceAll(List<MediaEntry> next) {
    state = AsyncData(next);
  }
}

void main() {
  testWidgets(
    'SearchScreen handles removal of a currently selected genre without crashing',
    (tester) async {
      final now = DateTime(2026, 11, 20);
      final controller = _MutableShelfController([
        MediaEntry(
          id: '1',
          type: MediaType.book,
          title: 'Dune',
          genre: 'Sci-Fi',
          status: MediaStatus.currentlyReading,
          createdAt: now,
          updatedAt: now,
        ),
        MediaEntry(
          id: '2',
          type: MediaType.book,
          title: 'Piranesi',
          genre: 'Fantasy',
          status: MediaStatus.completed,
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [mediaEntriesProvider.overrideWith(() => controller)],
          child: const MaterialApp(home: SearchScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Any genre'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sci-Fi').last);
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsOneWidget);
      expect(find.text('Piranesi'), findsNothing);

      // Remove the only Sci-Fi entry while 'Sci-Fi' is still selected.
      controller.replaceAll([
        MediaEntry(
          id: '2',
          type: MediaType.book,
          title: 'Piranesi',
          genre: 'Fantasy',
          status: MediaStatus.completed,
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Piranesi'), findsOneWidget);
    },
  );

  testWidgets('LibraryScreen filter Reset visually resets dropdowns', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 20);
    final controller = _MutableShelfController([
      MediaEntry(
        id: '1',
        type: MediaType.book,
        title: 'Dune',
        genre: 'Sci-Fi',
        releaseYear: 1965,
        status: MediaStatus.currentlyReading,
        createdAt: now,
        updatedAt: now,
      ),
      MediaEntry(
        id: '2',
        type: MediaType.book,
        title: 'Piranesi',
        genre: 'Fantasy',
        releaseYear: 2020,
        status: MediaStatus.completed,
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [mediaEntriesProvider.overrideWith(() => controller)],
        child: const MaterialApp(home: LibraryScreen(type: MediaType.book)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Filter & sort'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sci-Fi').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text('Sci-Fi'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text('Sci-Fi'),
      ),
      findsNothing,
    );

    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Piranesi'), findsOneWidget);
  });
}
