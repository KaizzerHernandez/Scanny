class AttendanceModel {
  final String id;
  final String eventId;
  final String studentProfileId;
  final String studentId;
  final String recordedBy;
  final String status;
  final DateTime recordedAt;

  // Joined display fields
  final String? eventTitle;
  final DateTime? eventDate;
  final String? eventLocation;
  final String? studentName;
  final String? course;
  final String? yearLevel;

  const AttendanceModel({
    required this.id,
    required this.eventId,
    required this.studentProfileId,
    required this.studentId,
    required this.recordedBy,
    required this.status,
    required this.recordedAt,
    this.eventTitle,
    this.eventDate,
    this.eventLocation,
    this.studentName,
    this.course,
    this.yearLevel,
  });

  factory AttendanceModel.fromMap(Map<String, dynamic> map) {
    final event = map['events'] as Map<String, dynamic>?;
    final student = map['students'] as Map<String, dynamic>?;

    return AttendanceModel(
      id: map['id'] as String,
      eventId: map['event_id'] as String,
      studentProfileId: map['student_profile_id'] as String,
      studentId: (map['student_id'] as String?) ?? '',
      recordedBy: map['recorded_by'] as String,
      status: (map['status'] as String?) ?? 'present',
      recordedAt: DateTime.parse(map['recorded_at'] as String).toLocal(),
      eventTitle: event?['title'] as String?,
      eventDate: event?['event_date'] != null
          ? DateTime.parse(event!['event_date'] as String)
          : null,
      eventLocation: event?['location'] as String?,
      studentName: student?['full_name'] as String?,
      course: student?['course'] as String?,
      yearLevel: student?['year_level'] as String?,
    );
  }
}

class AttendanceRecordResult {
  final bool success;
  final String code;
  final String message;
  final String? studentName;
  final String? studentId;

  const AttendanceRecordResult({
    required this.success,
    required this.code,
    required this.message,
    this.studentName,
    this.studentId,
  });

  factory AttendanceRecordResult.fromMap(Map<String, dynamic> map) {
    return AttendanceRecordResult(
      success: (map['success'] as bool?) ?? false,
      code: (map['code'] as String?) ?? 'UNKNOWN',
      message: (map['message'] as String?) ?? 'Unable to record attendance.',
      studentName: map['student_name'] as String?,
      studentId: map['student_id'] as String?,
    );
  }
}
