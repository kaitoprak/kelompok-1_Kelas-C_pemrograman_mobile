import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_shelf/data/media_catalog_service.dart';
import 'package:my_shelf/domain/media_entry.dart';
import 'package:my_shelf/features/edit_entry_screen.dart';
import 'package:my_shelf/providers/app_providers.dart';

void main() {
  void configureSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  // Typing a title triggers a debounced catalog lookup; answer it offline-style
  // so the tests never touch the network.
  MediaCatalogService offlineCatalog() {
    final service = MediaCatalogService(
      client: MockClient(
        (_) async => throw http.ClientException('No internet connection'),
      ),
    );
    addTearDown(service.close);
    return service;
  }

  Widget buildScreen(MediaType type, [MediaEntry? entry]) {
    return ProviderScope(
      overrides: [mediaCatalogProvider.overrideWithValue(offlineCatalog())],
      child: MaterialApp(
        home: EditEntryScreen(type: type, entry: entry),
      ),
    );
  }

  group('EditEntryScreen Form Validation', () {
    testWidgets('rejects empty title on save', (tester) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.book));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a title'), findsOneWidget);
    });

    testWidgets('rejects negative and zero total pages for books', (
      tester,
    ) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.book));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Test Book');
      final totalPagesField = find.widgetWithText(TextFormField, 'Total pages');

      // Test negative
      await tester.enterText(totalPagesField, '-10');
      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();
      expect(find.text('Negative values are not allowed'), findsOneWidget);

      // Test zero
      await tester.enterText(totalPagesField, '0');
      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();
      expect(find.text('Must be at least 1'), findsOneWidget);
    });

    testWidgets('rejects pages read greater than total pages', (tester) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.book));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Test Book');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Total pages'),
        '100',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Pages read'),
        '150',
      );

      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();

      expect(find.text('Cannot exceed total pages'), findsOneWidget);
    });

    testWidgets('rejects total pages less than pages read', (tester) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.book));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Test Book');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Pages read'),
        '50',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Total pages'),
        '30',
      );

      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();

      expect(find.text('Total cannot be less than pages read'), findsOneWidget);
    });

    testWidgets('rejects negative and exceeding episodes for series', (
      tester,
    ) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.series));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Test Series');
      final episodesField = find.widgetWithText(
        TextFormField,
        'Total episodes',
      );
      final watchedField = find.widgetWithText(
        TextFormField,
        'Episode watched',
      );

      // Negative episodes
      await tester.enterText(episodesField, '-5');
      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();
      expect(find.text('Negative values are not allowed'), findsOneWidget);

      // Watched exceeds total episodes
      await tester.enterText(episodesField, '10');
      await tester.enterText(watchedField, '15');
      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();
      expect(find.text('Cannot exceed total episodes'), findsOneWidget);
    });

    testWidgets('rejects current season exceeding total seasons', (
      tester,
    ) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.series));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Test Series');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Total seasons'),
        '3',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Current season'),
        '5',
      );

      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();

      expect(find.text('Cannot exceed total seasons'), findsOneWidget);
    });

    testWidgets(
      'keeps validation errors when the catalog lookup finishes afterwards',
      (tester) async {
        configureSize(tester);
        await tester.pumpWidget(buildScreen(MediaType.book));
        await tester.pumpAndSettle();

        // Save immediately, before the debounced catalog lookup has run.
        await tester.enterText(find.byType(TextFormField).first, 'Dune');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Total pages'),
          '-1',
        );
        await tester.tap(find.text('Save to shelf'));
        await tester.pump();
        expect(find.text('Negative values are not allowed'), findsOneWidget);

        // The (offline) lookup completes and inserts an error card above the
        // fields; the validation message must survive that rebuild.
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.textContaining('internet connection'), findsOneWidget);
        expect(find.text('Negative values are not allowed'), findsOneWidget);
      },
    );

    testWidgets('rejects malformed numbers and out-of-range years', (
      tester,
    ) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.movie));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Test Movie');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Duration in minutes'),
        '1-2',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Release year'),
        '1200',
      );
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid number'), findsOneWidget);
      expect(find.text('Must be at least 1800'), findsOneWidget);
    });

    testWidgets('strips letters from numeric fields as the user types', (
      tester,
    ) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.book));
      await tester.pumpAndSettle();

      final totalPagesField = find.widgetWithText(TextFormField, 'Total pages');
      await tester.enterText(totalPagesField, '12abc3');
      await tester.pump();

      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: totalPagesField,
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        '123',
      );
    });

    testWidgets('rejects invalid image URL format', (tester) async {
      configureSize(tester);
      await tester.pumpWidget(buildScreen(MediaType.movie));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Test Movie');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Or paste an image URL'),
        'invalid-url-string',
      );

      await tester.ensureVisible(find.text('Save to shelf'));
      await tester.tap(find.text('Save to shelf'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid URL (http or https)'), findsOneWidget);
    });
  });

  group('EditEntryScreen.dateError', () {
    final now = DateTime(2026, 5, 10, 15, 30);

    test('accepts empty, past, and same-day dates', () {
      expect(EditEntryScreen.dateError(null, 'Started', now: now), isNull);
      expect(
        EditEntryScreen.dateError(DateTime(2020, 1, 1), 'Started', now: now),
        isNull,
      );
      expect(
        EditEntryScreen.dateError(
          DateTime(2026, 5, 10, 23, 59),
          'Finished',
          now: now,
        ),
        isNull,
      );
    });

    test('rejects future dates and dates before 1900', () {
      expect(
        EditEntryScreen.dateError(DateTime(2026, 5, 11), 'Finished', now: now),
        'Finished date cannot be in the future',
      );
      expect(
        EditEntryScreen.dateError(DateTime(1899, 12, 31), 'Started', now: now),
        'Started date must be in 1900 or later',
      );
    });
  });
}
