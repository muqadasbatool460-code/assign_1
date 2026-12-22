/// Shared validation rules from Assignment 1. Kept independent of Firebase.
class AuthValidators {
  AuthValidators._();

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? email(String? value) =>
      _emailPattern.hasMatch((value ?? '').trim())
          ? null
          : 'Enter a valid email address';

  static String? name(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Please enter your name';
    if (name.length > 120) return 'Use at most 120 characters';
    return null;
  }

  static String? password(String? value) => (value ?? '').length >= 6
      ? null
      : 'Password must be at least 6 characters';

  static String? confirmPassword(String? value, String password) =>
      value == password ? null : 'Passwords do not match';
}
