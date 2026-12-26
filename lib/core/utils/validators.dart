/// Pure form validators shared by the auth screens (unit-tested).
abstract final class Validators {
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email address';
    if (v.length > 254 || !_email.hasMatch(v)) {
      return 'This is not a complete email address';
    }
    return null;
  }

  /// Sign-in: only require presence; the server decides validity.
  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter your password';
    return null;
  }

  /// Sign-up: at least 8 characters with a letter and a digit.
  static String? newPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Enter your password';
    if (v.length < 8) return 'Use at least 8 characters';
    if (v.length > 128) return 'Use at most 128 characters';
    if (!RegExp('[A-Za-z]').hasMatch(v) || !RegExp('[0-9]').hasMatch(v)) {
      return 'Use letters and numbers together';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Enter the password again';
    if (value != password) return 'The passwords are different';
    return null;
  }

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your name';
    if (v.length < 2) return 'Use at least 2 characters';
    if (v.length > 40) return 'Use at most 40 characters';
    return null;
  }
}
