import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/core/utils/error_messages.dart';

void main() {
  group('friendlyErrorMessage', () {
    test('maps FirebaseException permission-denied cleanly', () {
      final message = friendlyErrorMessage(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
        action: 'Could not save',
      );
      expect(
        message,
        'Could not save: You do not have permission to perform this action.',
      );
    });

    test('maps FirebaseException unavailable cleanly', () {
      final message = friendlyErrorMessage(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        action: 'Could not save',
      );
      expect(
        message,
        'Could not save: Check your internet connection and try again.',
      );
    });

    test('preserves StateError message with action prefix', () {
      final message = friendlyErrorMessage(
        StateError('Notification permission was not granted.'),
        action: 'Could not schedule reminder',
      );
      expect(
        message,
        'Could not schedule reminder: Notification permission was not granted.',
      );
    });

    test('hides raw details for unknown exceptions', () {
      final message = friendlyErrorMessage(
        Exception('internal stack detail'),
        action: 'Could not sign out',
      );
      expect(message, 'Could not sign out. Please try again.');
    });
  });
}
