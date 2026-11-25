import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// The stages of deleting an account, in the order they run.
enum AccountDeletionStep {
  reauthenticate,
  profile,
  follows,
  publicMedia,
  privateMedia,
  devices,
  covers,
  userDocument,
  authAccount,
}

/// Deleting the account stopped at [step]. Everything before it is done;
/// every step is idempotent, so calling [AccountDeletionService.deleteAccount]
/// again resumes safely.
class AccountDeletionException implements Exception {
  const AccountDeletionException(this.step, this.code);

  final AccountDeletionStep step;

  /// A Firebase error code (for example `wrong-password`,
  /// `requires-recent-login`, `unavailable`) or `unknown`.
  final String code;

  /// The password was rejected, or Firebase wants a fresh sign-in.
  bool get needsPassword =>
      code == 'wrong-password' ||
      code == 'invalid-credential' ||
      code == 'requires-recent-login' ||
      code == 'user-mismatch';

  @override
  String toString() => 'AccountDeletionException(${step.name}, $code)';
}

/// Removes everything a user owns in Firestore (and optionally Storage).
///
/// Each method deletes only documents that belong to [uid] and is safe to
/// call again after a partial failure. Reads go to the server, never to the
/// offline cache, so a cleanup cannot "succeed" on stale local data.
abstract interface class AccountDataCleaner {
  Future<void> deleteProfileAndUsername(String uid);
  Future<void> deleteFollows(String uid);
  Future<void> deletePublicMedia(String uid);
  Future<void> deletePrivateMedia(String uid);
  Future<void> deleteDevices(String uid);
  Future<void> deleteUserDocument(String uid);
}

/// Deletes the signed-in user's data and then their Firebase Auth account.
///
/// Runs entirely on the client with the user's own permissions (see the
/// delete rules in firestore.rules): no admin access is involved. The Auth
/// account is removed last, so a failure part-way leaves the user signed in
/// and able to retry.
class AccountDeletionService {
  AccountDeletionService({
    required this._auth,
    required this._cleaner,
    this._deleteCovers,
  });

  final FirebaseAuth _auth;
  final AccountDataCleaner _cleaner;
  final Future<void> Function(String uid)? _deleteCovers;

  /// Re-authenticates with [password], deletes all data owned by the user,
  /// then deletes the Auth account. Throws [AccountDeletionException].
  ///
  /// [beforeCleanup] runs once the password is confirmed and before any
  /// data is deleted (used to stop push notifications); its errors are
  /// ignored.
  Future<void> deleteAccount({
    required String password,
    Future<void> Function(String uid)? beforeCleanup,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AccountDeletionException(
        AccountDeletionStep.reauthenticate,
        'no-current-user',
      );
    }
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw const AccountDeletionException(
        AccountDeletionStep.reauthenticate,
        'no-email',
      );
    }
    // Firebase only deletes accounts that signed in recently; asking for the
    // password up front also confirms that the owner is at the keyboard.
    await _run(
      AccountDeletionStep.reauthenticate,
      () => user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      ),
    );

    final uid = user.uid;
    if (beforeCleanup != null) {
      try {
        await beforeCleanup(uid);
      } catch (_) {
        // Best effort; the devices step below removes stored tokens anyway.
      }
    }
    // The profile goes first: once it is gone nobody can start following
    // this account, so the follow cleanup below cannot miss new documents.
    await _run(
      AccountDeletionStep.profile,
      () => _cleaner.deleteProfileAndUsername(uid),
    );
    await _run(AccountDeletionStep.follows, () => _cleaner.deleteFollows(uid));
    await _run(
      AccountDeletionStep.publicMedia,
      () => _cleaner.deletePublicMedia(uid),
    );
    await _run(
      AccountDeletionStep.privateMedia,
      () => _cleaner.deletePrivateMedia(uid),
    );
    await _run(AccountDeletionStep.devices, () => _cleaner.deleteDevices(uid));
    final deleteCovers = _deleteCovers;
    if (deleteCovers != null) {
      await _run(AccountDeletionStep.covers, () => deleteCovers(uid));
    }
    await _run(
      AccountDeletionStep.userDocument,
      () => _cleaner.deleteUserDocument(uid),
    );
    await _run(AccountDeletionStep.authAccount, user.delete);
  }

  static Future<void> _run(
    AccountDeletionStep step,
    Future<Object?> Function() action,
  ) async {
    try {
      await action();
    } on FirebaseException catch (error) {
      throw AccountDeletionException(step, error.code);
    } on AccountDeletionException {
      rethrow;
    } catch (_) {
      // The cause is not included: it may carry document data.
      throw AccountDeletionException(step, 'unknown');
    }
  }
}

/// [AccountDataCleaner] for the Firestore layout described in ERD.md.
class FirestoreAccountDataCleaner implements AccountDataCleaner {
  FirestoreAccountDataCleaner(this._firestore);

  final FirebaseFirestore _firestore;

  /// Below Firestore's 500 writes per batch.
  static const batchSize = 400;
  static const _server = GetOptions(source: Source.server);

  @override
  Future<void> deleteProfileAndUsername(String uid) async {
    final profileRef = _firestore.collection('profiles').doc(uid);
    final profile = await profileRef.get(_server);
    final username = profile.data()?['username'];
    final batch = _firestore.batch();
    if (username is String && username.isNotEmpty) {
      final claimRef = _firestore.collection('usernames').doc(username);
      final claim = await claimRef.get(_server);
      // Never release a name that belongs to someone else.
      if (claim.data()?['uid'] == uid) batch.delete(claimRef);
    }
    if (profile.exists) batch.delete(profileRef);
    await batch.commit();

    // Claims left behind by an earlier, interrupted rename or deletion.
    await _deleteAll(
      _firestore.collection('usernames').where('uid', isEqualTo: uid),
    );
  }

  @override
  Future<void> deleteFollows(String uid) async {
    final follows = _firestore.collection('follows');
    await _deleteAll(follows.where('followerId', isEqualTo: uid));
    await _deleteAll(follows.where('followeeId', isEqualTo: uid));
  }

  @override
  Future<void> deletePublicMedia(String uid) => _deleteAll(
    _firestore.collection('public_media').where('owner_id', isEqualTo: uid),
  );

  @override
  Future<void> deletePrivateMedia(String uid) =>
      _deleteAll(_firestore.collection('users').doc(uid).collection('media'));

  @override
  Future<void> deleteDevices(String uid) =>
      _deleteAll(_firestore.collection('users').doc(uid).collection('devices'));

  @override
  Future<void> deleteUserDocument(String uid) =>
      _firestore.collection('users').doc(uid).delete();

  /// Deletes every document [query] matches, in batches, until none is left.
  Future<void> _deleteAll(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snapshot = await query.limit(batchSize).get(_server);
      if (snapshot.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final document in snapshot.docs) {
        batch.delete(document.reference);
      }
      await batch.commit();
      if (snapshot.docs.length < batchSize) return;
    }
  }
}
