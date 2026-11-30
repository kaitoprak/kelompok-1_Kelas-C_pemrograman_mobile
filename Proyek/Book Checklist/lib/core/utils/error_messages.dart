import 'package:firebase_core/firebase_core.dart';

/// Maps common Firebase and platform errors to concise, user-facing messages
/// without exposing raw exception internals.
String friendlyErrorMessage(Object error, {required String action}) {
  if (error is FirebaseException) {
    final detail = switch (error.code) {
      'permission-denied' =>
        'You do not have permission to perform this action.',
      'unavailable' || 'network-request-failed' =>
        'Check your internet connection and try again.',
      'deadline-exceeded' => 'The request timed out. Please try again.',
      'unauthenticated' => 'Please sign in again and retry.',
      'not-found' => 'The requested item could not be found.',
      'invalid-argument' => 'Some of the submitted data is invalid.',
      _ => 'Please try again.',
    };
    return '$action: $detail';
  }
  if (error is UnsupportedError) {
    return '$action: ${error.message ?? 'This feature is not supported on this device.'}';
  }
  if (error is StateError) {
    return '$action: ${error.message}';
  }
  return '$action. Please try again.';
}
