import 'package:flutter_test/flutter_test.dart';
import 'package:scanny/utils/validators.dart';

/// Unit tests for Student ID format validation and OCR text extraction.
void main() {
  group('Validators.validateStudentId', () {
    test('accepts valid student ID format', () {
      // Verify standard and lowercase-lq IDs pass validation.
      expect(Validators.validateStudentId('2024-00000-LQ-0'), isNull);
      expect(Validators.validateStudentId('2023-12345-lq-9'), isNull);
    });

    test('rejects invalid student ID formats', () {
      // Verify wrong digit count, wrong campus code, and empty input fail.
      expect(
        Validators.validateStudentId('2024-0000-LQ-0'),
        'Invalid Student ID format. Use 2024-00000-LQ-0.',
      );
      expect(
        Validators.validateStudentId('2024-00000-XX-0'),
        'Invalid Student ID format. Use 2024-00000-LQ-0.',
      );
      expect(Validators.validateStudentId(''), 'Student ID is required.');
    });
  });

  group('Validators.extractStudentIdFromText', () {
    test('extracts student ID from noisy OCR text', () {
      // Verify uppercase normalization and extraction from multi-line OCR text.
      const sample = 'PUP LOPEZ\nSTUDENT NO: 2024-01234-lq-5\nBSIT 2-1';
      expect(
        Validators.extractStudentIdFromText(sample),
        '2024-01234-LQ-5',
      );
    });

    test('returns null when no valid ID is present', () {
      // Verify non-matching text returns null instead of throwing.
      expect(Validators.extractStudentIdFromText('No ID here'), isNull);
    });
  });
}
