import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/daily_reminder_service.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  group('DailyReminderService.nextOccurrence', () {
    test('returns today when the reminder time is still ahead', () {
      final now = tz.TZDateTime.utc(2025, 1, 2, 8, 15);

      final result = DailyReminderService.nextOccurrence(
        now,
        const TimeOfDay(hour: 9, minute: 30),
      );

      expect(result, tz.TZDateTime.utc(2025, 1, 2, 9, 30));
    });

    test('returns tomorrow when the reminder time has passed', () {
      final now = tz.TZDateTime.utc(2025, 1, 2, 9, 30);

      final result = DailyReminderService.nextOccurrence(
        now,
        const TimeOfDay(hour: 9, minute: 30),
      );

      expect(result, tz.TZDateTime.utc(2025, 1, 3, 9, 30));
    });
  });
}
