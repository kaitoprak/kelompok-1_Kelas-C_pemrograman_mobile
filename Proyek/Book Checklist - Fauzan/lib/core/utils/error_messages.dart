import 'package:firebase_core/firebase_core.dart';

import '../../data/cover_storage.dart';
import '../../data/media_catalog_service.dart';

/// A short, user-facing explanation of [error] for snackbars and dialogs.
///
/// Never shows raw exception text (class names, stack details, server
/// messages): those mean nothing to users and may reveal internals.
String friendlyErrorMessage(Object error) => switch (error) {
  FirebaseException(code: 'permission-denied') =>
    'You do not have permission to do this. If you just verified your '
        'email, open Profile and tap "I\'ve verified".',
  FirebaseException(
    code: 'unavailable' || 'network-request-failed' || 'deadline-exceeded',
  ) =>
    'Check your internet connection and try again.',
  FirebaseException(code: 'unauthenticated') =>
    'Your session has expired. Please sign in again.',
  FirebaseException(code: 'resource-exhausted' || 'too-many-requests') =>
    'Too many requests. Please wait a moment and try again.',
  CoverValidationException(:final message) => message,
  MediaCatalogException() => catalogErrorMessage(error),
  // Our own StateErrors carry user-readable sentences (for example
  // "Notification permission was not granted.").
  StateError(:final message) => message,
  UnsupportedError(:final message?) => message,
  _ => 'Something went wrong. Please try again.',
};
