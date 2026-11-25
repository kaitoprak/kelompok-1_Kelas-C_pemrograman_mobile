import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  AuthRepository(this._firebaseAuth);

  final FirebaseAuth _firebaseAuth;

  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) => _firebaseAuth.signInWithEmailAndPassword(
    email: email.trim(),
    password: password,
  );

  /// Creates the account and sends the verification email.
  ///
  /// A failure to send the email does not fail the registration: the account
  /// exists by then, and the user can resend the link from the Profile tab.
  Future<UserCredential> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final credential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user?.updateDisplayName(displayName.trim());
    try {
      await credential.user?.sendEmailVerification();
    } on FirebaseAuthException {
      // Resendable later; see EmailVerificationController.resend().
    }
    return credential;
  }

  /// Sends (or resends) the verification email to the signed-in user.
  Future<void> sendEmailVerification() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) throw StateError('Sign in first.');
    await user.sendEmailVerification();
  }

  /// Reloads the signed-in user from Firebase and returns whether their
  /// email is verified now (the cached [User] does not update by itself).
  Future<bool> reloadEmailVerified() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = _firebaseAuth.currentUser;
    final verified = refreshed?.emailVerified ?? false;
    // Refresh the ID token too, so its email_verified claim (what security
    // rules would see) matches as soon as the email is verified.
    if (verified) await refreshed?.getIdToken(true);
    return verified;
  }

  Future<void> sendPasswordResetEmail(String email) =>
      _firebaseAuth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _firebaseAuth.signOut();
}
