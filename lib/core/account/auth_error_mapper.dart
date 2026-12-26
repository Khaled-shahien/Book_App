/// Turns Firebase Auth error codes into texts for the reader.
///
/// A wrong email and a wrong password share one message, so that nobody can
/// find out which addresses have an account.
abstract final class AuthErrorMapper {
  static const invalidCredentials = 'The email or password is not right.';

  /// For someone who is signed in, where only the password was asked.
  static const wrongPassword = 'The password is not right.';

  static String message(String code) => switch (code) {
    'invalid-credential' ||
    'invalid-login-credentials' ||
    'user-not-found' ||
    'wrong-password' => invalidCredentials,
    'invalid-email' => 'This email address is not valid.',
    'user-disabled' => 'This account has been turned off.',
    'email-already-in-use' => 'An account with this email already exists.',
    'weak-password' => 'Choose a longer password, at least 8 characters.',
    'operation-not-allowed' => 'Signing in with email is not available.',
    'too-many-requests' => 'Too many tries. Wait a moment and try again.',
    'network-request-failed' ||
    'unavailable' ||
    'deadline-exceeded' => 'You seem to be offline. Check your connection.',
    'requires-recent-login' => 'Sign in again to continue.',
    _ => 'Something went wrong. Try again.',
  };
}
