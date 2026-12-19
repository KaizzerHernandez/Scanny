enum UserRole {
  student,
  officer,
  admin;

  static UserRole fromString(String value) {
    switch (value.toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'officer':
        return UserRole.officer;
      default:
        return UserRole.student;
    }
  }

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

  bool get hasOfficerPrivileges =>
      this == UserRole.officer || this == UserRole.admin;
}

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

  factory AppUser.fromMaps({
    required Map<String, dynamic> profile,
    required Map<String, dynamic>? student,
  }) {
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

  factory OfficerRequest.fromMap(Map<String, dynamic> map) {
    final profile = map['profiles'] as Map<String, dynamic>?;
    final student = map['students'] as Map<String, dynamic>?;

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
