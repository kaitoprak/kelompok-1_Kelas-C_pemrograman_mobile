import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../domain/media_entry.dart';

class FirestoreMediaRepository {
  FirestoreMediaRepository(this._firestore, this._firebaseAuth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;

  CollectionReference<Map<String, dynamic>> _entriesForCurrentUser() {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw StateError('Sign in before accessing your shelf.');
    }
    return _firestore.collection('users').doc(user.uid).collection('media');
  }

  String newEntryId() => _entriesForCurrentUser().doc().id;

  /// The whole shelf, most recently updated first.
  ///
  /// Documents that cannot be read (see [MediaEntry.problemIn]) are skipped
  /// and logged instead of failing the whole shelf; they are never rewritten
  /// or deleted. Network and permission errors still throw.
  ///
  /// Sorted here rather than with `orderBy('updated_at')`: an orderBy query
  /// silently drops documents that lack the field, and the shelf is always
  /// read in full anyway.
  Future<List<MediaEntry>> getAll() async {
    final snapshot = await _entriesForCurrentUser().get();
    final result = parseMediaDocuments([
      for (final document in snapshot.docs) (document.id, document.data()),
    ]);
    _logSkipped(result.skipped);
    return result.entries;
  }

  /// The entry with [id], or null if it does not exist or cannot be read.
  Future<MediaEntry?> getById(String id) async {
    final document = await _entriesForCurrentUser().doc(id).get();
    final data = document.data();
    if (data == null) return null;
    final result = parseMediaDocuments([(document.id, data)]);
    _logSkipped(result.skipped);
    return result.entries.firstOrNull;
  }

  static void _logSkipped(List<SkippedMediaDocument> skipped) {
    for (final document in skipped) {
      // Only the random document id and the field name: no uid, no content.
      debugPrint(
        'MyShelf: skipped media document ${document.id}: '
        '${document.problem}',
      );
    }
  }

  /// Saves [entry] and keeps its shared copy in `public_media` in sync.
  ///
  /// The public copy is only removed when [wasPublic] says one exists: a
  /// delete of a missing document is rejected by the security rules on older
  /// deployments, which would fail the whole batch (and the save with it).
  Future<MediaEntry> save(MediaEntry entry, {bool wasPublic = false}) async {
    final collection = _entriesForCurrentUser();
    final document = entry.id == null
        ? collection.doc()
        : collection.doc(entry.id);
    final data = entry.toMap()..remove('id');
    final userId = _firebaseAuth.currentUser!.uid;
    final publicDocument = _firestore
        .collection('public_media')
        .doc('${userId}_${document.id}');
    final batch = _firestore.batch()..set(document, data);
    if (entry.visibility == MediaVisibility.public) {
      batch.set(publicDocument, _publicCopy(entry, userId));
    } else if (wasPublic) {
      batch.delete(publicDocument);
    }
    await batch.commit();
    return entry.copyWith(id: document.id);
  }

  Future<void> delete(String id, {bool wasPublic = false}) async {
    final userId = _firebaseAuth.currentUser!.uid;
    final batch = _firestore.batch()..delete(_entriesForCurrentUser().doc(id));
    if (wasPublic) {
      batch.delete(_firestore.collection('public_media').doc('${userId}_$id'));
    }
    await batch.commit();
  }

  Map<String, Object?> _publicCopy(MediaEntry entry, String userId) => {
    'owner_id': userId,
    'type': entry.type.name,
    'title': entry.title,
    'creator': entry.creator,
    'image_url': entry.imageUrl,
    'genre': entry.genre,
    'release_year': entry.releaseYear,
    'duration_minutes': entry.durationMinutes,
    'synopsis': entry.synopsis,
    'total_seasons': entry.totalSeasons,
    'total_episodes': entry.totalEpisodes,
    'shared_at': FieldValue.serverTimestamp(),
  };
}

/// A media document that [parseMediaDocuments] could not read.
class SkippedMediaDocument {
  const SkippedMediaDocument(this.id, this.problem);

  final String id;

  /// Which field is wrong (never the value), e.g. "field 'status' has an
  /// unknown value".
  final String problem;
}

/// Readable entries (newest `updated_at` first) and the skipped documents.
typedef MediaParseResult = ({
  List<MediaEntry> entries,
  List<SkippedMediaDocument> skipped,
});

/// Turns raw `users/{uid}/media` documents into entries, one document at a
/// time, so a single broken document never hides the rest of the shelf.
/// Used by [FirestoreMediaRepository] and the live shelf watcher.
MediaParseResult parseMediaDocuments(
  List<(String, Map<String, dynamic>)> documents,
) {
  final entries = <MediaEntry>[];
  final skipped = <SkippedMediaDocument>[];
  for (final (id, data) in documents) {
    final map = <String, Object?>{
      ...data,
      'id': id,
      for (final field in const [
        'started_at',
        'completed_at',
        'created_at',
        'updated_at',
      ])
        if (data.containsKey(field)) field: _milliseconds(data[field]),
    };
    final problem = MediaEntry.problemIn(map);
    if (problem != null) {
      skipped.add(SkippedMediaDocument(id, problem));
      continue;
    }
    try {
      entries.add(MediaEntry.fromMap(map));
    } catch (_) {
      skipped.add(SkippedMediaDocument(id, 'document could not be read'));
    }
  }
  // Ties (same updated_at) fall back to the id, so the order is stable.
  entries.sort((a, b) {
    final byDate = b.updatedAt.compareTo(a.updatedAt);
    return byDate != 0 ? byDate : (a.id ?? '').compareTo(b.id ?? '');
  });
  return (
    entries: List.unmodifiable(entries),
    skipped: List.unmodifiable(skipped),
  );
}

/// Dates may be stored as epoch milliseconds (what the app writes) or as
/// Firestore timestamps (edited by hand in the console). Anything else is
/// passed through so [MediaEntry.problemIn] can report it.
Object? _milliseconds(Object? value) => switch (value) {
  Timestamp timestamp => timestamp.millisecondsSinceEpoch,
  DateTime date => date.millisecondsSinceEpoch,
  _ => value,
};
