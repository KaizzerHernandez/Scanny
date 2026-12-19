class Validators {
  static final RegExp studentIdRegex = RegExp(r'^\d{4}-\d{5}-LQ-\d$');
  static final RegExp studentIdSearchRegex = RegExp(r'\b\d{4}-\d{5}-LQ-\d\b');
  static final RegExp emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String normalizeStudentId(String value) {
    return value.trim().toUpperCase();
  }

  static String? validateStudentId(String? value) {
    final normalized = normalizeStudentId(value ?? '');
    if (normalized.isEmpty) {
      return 'Student ID is required.';
    }
    if (!studentIdRegex.hasMatch(normalized)) {
      return 'Invalid Student ID format. Use 2024-00000-LQ-0.';
    }
    return null;
  }

  static String? extractStudentIdFromText(String rawText) {
    final normalized = rawText.toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    final match = studentIdSearchRegex.firstMatch(normalized);
    return match?.group(0);
  }

  static String? validateRequired(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Email address is required.';
    }
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required.';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != password) {
      return 'Passwords do not match.';
    }
    return null;
  }
}
