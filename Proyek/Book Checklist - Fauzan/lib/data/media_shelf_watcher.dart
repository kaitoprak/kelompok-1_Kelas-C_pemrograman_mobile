import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/media_entry.dart';
import 'firestore_media_repository.dart';

/// One real-time view of the signed-in user's shelf.
class ShelfSnapshot {
  const ShelfSnapshot({
    required this.entries,
    required this.skipped,
    required this.fromCache,
    required this.pendingIds,
  });

  /// Readable entries, newest `updated_at` first (see parseMediaDocuments).
  final List<MediaEntry> entries;
  final List<SkippedMediaDocument> skipped;

  /// The data comes from the device cache, not confirmed by the server
  /// (typically: offline).
  final bool fromCache;

  /// Entries with local changes the server has not confirmed yet.
  final Set<String> pendingIds;
}

/// How the shelf on screen relates to the server.
enum ShelfSyncStatus {
  /// Everything on screen is confirmed by the server.
  synced,

  /// Some changes are saved on this device and still uploading.
  pending,

  /// No connection: showing the copy cached on this device.
  offline,

  /// Live updates stopped with an error (the last data stays on screen).
  error,

  /// No live view (not signed in, still loading, or real-time disabled).
  unknown,
}

/// The status to show for the latest [snapshot] of the live shelf, or
/// after the stream failed ([hasError]).
ShelfSyncStatus syncStatusFor(
  ShelfSnapshot? snapshot, {
  bool hasError = false,
}) {
  if (hasError) return ShelfSyncStatus.error;
  if (snapshot == null) return ShelfSyncStatus.unknown;
  if (snapshot.pendingIds.isNotEmpty) return ShelfSyncStatus.pending;
  if (snapshot.fromCache) return ShelfSyncStatus.offline;
  return ShelfSyncStatus.synced;
}

/// Streams `users/{uid}/media` with metadata changes, so the UI learns when
/// a write is confirmed by the server and when it is offline. Broken
/// documents are skipped exactly like [FirestoreMediaRepository.getAll].
class MediaShelfWatcher {
  MediaShelfWatcher(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<ShelfSnapshot> watch(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .collection('media')
      .snapshots(includeMetadataChanges: true)
      .map((snapshot) {
        final result = parseMediaDocuments([
          for (final document in snapshot.docs) (document.id, document.data()),
        ]);
        for (final document in result.skipped) {
          debugPrint(
            'MyShelf: skipped media document ${document.id}: '
            '${document.problem}',
          );
        }
        return ShelfSnapshot(
          entries: result.entries,
          skipped: result.skipped,
          fromCache: snapshot.metadata.isFromCache,
          pendingIds: {
            for (final document in snapshot.docs)
              if (document.metadata.hasPendingWrites) document.id,
          },
        );
      });
}
