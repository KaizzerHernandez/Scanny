/// Input and Student ID format validators (`YYYY-NNNNN-LQ-D`).
class Validators {
  static final RegExp studentIdRegex = RegExp(r'^\d{4}-\d{5}-LQ-\d$');
  static final RegExp studentIdSearchRegex = RegExp(r'\b\d{4}-\d{5}-LQ-\d\b');
  static final RegExp emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Trims whitespace and uppercases a Student ID string.
  static String normalizeStudentId(String value) {
    // Remove surrounding spaces and convert letters to uppercase.
    return value.trim().toUpperCase();
  }

  /// Validates the official Student ID format (`2024-00000-LQ-0`).
  static String? validateStudentId(String? value) {
    // Normalize input before checking emptiness and regex format.
    final normalized = normalizeStudentId(value ?? '');
    if (normalized.isEmpty) {
      return 'Student ID is required.';
    }
    // Enforce the `YYYY-NNNNN-LQ-D` pattern.
    if (!studentIdRegex.hasMatch(normalized)) {
      return 'Invalid Student ID format. Use 2024-00000-LQ-0.';
    }
    return null;
  }

  /// Extracts the first matching Student ID from OCR text, normalizing dashes.
  static String? extractStudentIdFromText(String rawText) {
    // Uppercase text, unify unicode dashes, and collapse whitespace.
    final normalized = rawText
        .toUpperCase()
        .replaceAll(RegExp(r'\s*[-–—]\s*'), '-')
        .replaceAll(RegExp(r'\s+'), ' ');
    // Search for the first valid Student ID token.
    final match = studentIdSearchRegex.firstMatch(normalized);
    return match?.group(0);
  }

  /// Ensures a non-empty value for required form fields.
  static String? validateRequired(String? value, String label) {
    // Reject null or whitespace-only strings.
    if (value == null || value.trim().isEmpty) {
      return '$label is required.';
    }
    return null;
  }

  /// Checks for a non-empty, syntactically valid email address.
  static String? validateEmail(String? value) {
    // Trim whitespace before checking emptiness and email regex.
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Email address is required.';
    }
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  /// Enforces minimum password length (6 characters).
  static String? validatePassword(String? value) {
    // Verify password is present and at least 6 characters long.
    if (value == null || value.isEmpty) {
      return 'Password is required.';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  /// Verifies that confirmation input matches the password field.
  static String? validateConfirmPassword(String? value, String password) {
    // Reject empty confirmation or mismatch with the primary password.
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != password) {
      return 'Passwords do not match.';
    }
    return null;
  }
}
