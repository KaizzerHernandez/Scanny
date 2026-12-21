/// Role assigned to an account in `profiles.role`.
enum UserRole {
  student,
  officer,
  admin;

  /// Parses a role string from Supabase, defaulting to `student`.
  static UserRole fromString(String value) {
    // Match case-insensitively against known roles.
    switch (value.toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'officer':
        return UserRole.officer;
      default:
        return UserRole.student;
    }
  }

  /// Returns the human-readable label for this role.
  String get label {
    switch (this) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.officer:
        return 'Officer';
      case UserRole.student:
        return 'Student';
    }
  }

  /// Returns `true` if the user can access Officer Mode screens.
  bool get hasOfficerPrivileges =>
      this == UserRole.officer || this == UserRole.admin;
}

/// Combined profile and student record for the signed-in user.
class AppUser {
  final String id;
  final String email;
  final String fullName;
  final UserRole role;
  final String studentId;
  final String course;
  final String yearLevel;

  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.studentId,
    required this.course,
    required this.yearLevel,
  });

  /// Combines `profiles` and `students` rows into one user model.
  factory AppUser.fromMaps({
    required Map<String, dynamic> profile,
    required Map<String, dynamic>? student,
  }) {
    // Map profile fields first, then safely read optional student fields.
    return AppUser(
      id: profile['id'] as String,
      email: (profile['email'] as String?) ?? '',
      fullName: (profile['full_name'] as String?) ?? '',
      role: UserRole.fromString((profile['role'] as String?) ?? 'student'),
      studentId: (student?['student_id'] as String?) ?? '',
      course: (student?['course'] as String?) ?? '',
      yearLevel: (student?['year_level'] as String?) ?? '',
    );
  }
}

/// Represents a student's application for officer access.
class OfficerRequest {
  final String id;
  final String studentProfileId;
  final String requestedPosition;
  final String reason;
  final String status;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? studentName;
  final String? studentId;
  final String? course;
  final String? yearLevel;

  const OfficerRequest({
    required this.id,
    required this.studentProfileId,
    required this.requestedPosition,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.reviewedAt,
    this.studentName,
    this.studentId,
    this.course,
    this.yearLevel,
  });

  /// Builds an [OfficerRequest] from a Supabase row and optional joined maps.
  factory OfficerRequest.fromMap(Map<String, dynamic> map) {
    // Extract optional nested `profiles` and `students` maps if merged.
    final profile = map['profiles'] as Map<String, dynamic>?;
    final student = map['students'] as Map<String, dynamic>?;

    // Parse timestamps to local time and populate applicant metadata.
    return OfficerRequest(
      id: map['id'] as String,
      studentProfileId: map['student_profile_id'] as String,
      requestedPosition: (map['requested_position'] as String?) ?? '',
      reason: (map['reason'] as String?) ?? '',
      status: (map['status'] as String?) ?? 'pending',
      createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
      reviewedAt: map['reviewed_at'] != null
          ? DateTime.parse(map['reviewed_at'] as String).toLocal()
          : null,
      studentName: (student?['full_name'] as String?) ??
          (profile?['full_name'] as String?),
      studentId: student?['student_id'] as String?,
      course: student?['course'] as String?,
      yearLevel: student?['year_level'] as String?,
    );
  }
}
