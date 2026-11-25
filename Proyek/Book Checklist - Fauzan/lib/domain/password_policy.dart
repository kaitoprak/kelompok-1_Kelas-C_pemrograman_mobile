/// Password rules for new passwords (registration).
///
/// Sign-in deliberately does not apply them: accounts created under the old
/// 6-character minimum must keep working. Firebase Authentication can enforce
/// the same policy server-side; see README "Kebijakan password".
abstract final class PasswordPolicy {
  static const minLength = 8;

  /// Firebase accepts at most 4096 characters; a lower cap keeps typos and
  /// pasted garbage out without bothering real users.
  static const maxLength = 128;

  static const description =
      'At least $minLength characters, with at least one letter and one '
      'number.';

  static final _letter = RegExp(r'[A-Za-z]');
  static final _digit = RegExp(r'[0-9]');

  /// A user-facing reason why [password] is not acceptable, or null.
  ///
  /// [email] (optional) rejects passwords that are just the email address
  /// or its local part. The password itself never appears in the message.
  static String? check(String password, {String? email}) {
    if (password.isEmpty) return 'Enter a password.';
    if (password.length < minLength) {
      return 'Use at least $minLength characters.';
    }
    if (password.length > maxLength) {
      return 'Use $maxLength characters or fewer.';
    }
    if (password.trim().isEmpty) return 'A password cannot be only spaces.';
    if (!_letter.hasMatch(password) || !_digit.hasMatch(password)) {
      return 'Use at least one letter and one number.';
    }
    final normalizedEmail = email?.trim().toLowerCase() ?? '';
    if (normalizedEmail.isNotEmpty) {
      final lowered = password.toLowerCase();
      final localPart = normalizedEmail.split('@').first;
      if (lowered == normalizedEmail ||
          (localPart.isNotEmpty && lowered == localPart)) {
        return "Don't use your email address as your password.";
      }
    }
    return null;
  }
}
