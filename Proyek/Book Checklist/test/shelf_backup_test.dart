import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/core/utils/shelf_backup.dart';
import 'package:my_shelf/domain/media_entry.dart';

void main() {
  group('parseShelfBackupJson', () {
    test('parses exported backup, clears local paths/ids, and skips duplicates', () {
      final now = DateTime(2026, 5, 1);
      final existing = [
        MediaEntry(
          id: 'existing-1',
          type: MediaType.book,
          title: 'Dune',
          creator: 'Frank Herbert',
          status: MediaStatus.completed,
          createdAt: now,
          updatedAt: now,
        ),
      ];
      final backupJson = jsonEncode({
        'app': 'MyShelf',
        'version': 1,
        'entries': [
          {
            'id': 'old-1',
            'type': 'book',
            'title': 'Dune',
            'creator': 'Frank Herbert',
            'status': 'completed',
            'image_path': '/local/device/cover.jpg',
          },
          {
            'id': 'old-2',
            'type': 'movie',
            'title': 'Arrival',
            'creator': 'Denis Villeneuve',
            'status': 'completed',
            'duration_minutes': 116,
            'image_path': '/local/device/arrival.jpg',
            'image_url': 'https://example.com/arrival.jpg',
          },
          {'invalid': true},
        ],
      });

      final plan = parseShelfBackupJson(backupJson, existing: existing);

      expect(plan.entriesToImport, hasLength(1));
      expect(plan.duplicateCount, 1);
      expect(plan.skippedCount, 1);
      final imported = plan.entriesToImport.single;
      expect(imported.id, isNull);
      expect(imported.imagePath, isNull);
      expect(imported.title, 'Arrival');
      expect(imported.creator, 'Denis Villeneuve');
      expect(imported.imageUrl, 'https://example.com/arrival.jpg');
    });

    test('rejects invalid JSON and non-backup structures', () {
      expect(() => parseShelfBackupJson(''), throwsFormatException);
      expect(() => parseShelfBackupJson('{not-json'), throwsFormatException);
      expect(
        () => parseShelfBackupJson('{"hello":"world"}'),
        throwsFormatException,
      );
      expect(
        () => parseShelfBackupJson('{"entries":[{"bad":1}]}'),
        throwsFormatException,
      );
    });
  });
}
