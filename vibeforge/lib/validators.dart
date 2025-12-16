// lib/validators.dart
class Validators {
  // Validates an email address format
  static String? validateEmail(String? email) {
    if (email == null || email.isEmpty) {
      return 'Email cannot be empty.';
    }
    // Simple regex for email validation
    final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
    if (!emailRegex.hasMatch(email)) {
      return 'Please enter a valid email address.';
    }
    return null; // No error
  }

  // Validates a password (minimum 6 characters as required by Firebase)
  static String? validatePassword(String? password) {
    if (password == null || password.isEmpty) {
      return 'Password cannot be empty.';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null; // No error
  }

  // Validates a username (e.g., cannot be empty)
  static String? validateUsername(String? username) {
    if (username == null || username.isEmpty) {
      return 'Username cannot be empty.';
    }
    if (username.length < 3) {
      return 'Username must be at least 3 characters.';
    }
    return null; // No error
  }
}
