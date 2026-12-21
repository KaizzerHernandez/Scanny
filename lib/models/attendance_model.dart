/// Represents a recorded student attendance entry for an event.
class AttendanceModel {
  final String id;
  final String eventId;
  final String studentProfileId;
  final String studentId;
  final String recordedBy;
  final String status;
  final DateTime recordedAt;
  final DateTime? timeOutAt;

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
    this.timeOutAt,
    this.eventTitle,
    this.eventDate,
    this.eventLocation,
    this.studentName,
    this.course,
    this.yearLevel,
  });

  /// Parses an `attendance` row along with optional joined `events`/`students`.
  factory AttendanceModel.fromMap(Map<String, dynamic> map) {
    // Extract optional joined maps for event and student display fields.
    final event = map['events'] as Map<String, dynamic>?;
    final student = map['students'] as Map<String, dynamic>?;

    // Build model with local recorded timestamp and joined metadata.
    return AttendanceModel(
      id: map['id'] as String,
      eventId: map['event_id'] as String,
      studentProfileId: map['student_profile_id'] as String,
      studentId: (map['student_id'] as String?) ?? '',
      recordedBy: map['recorded_by'] as String,
      status: (map['status'] as String?) ?? 'present',
      recordedAt: DateTime.parse(map['recorded_at'] as String).toLocal(),
      timeOutAt: map['time_out_at'] != null
          ? DateTime.parse(map['time_out_at'] as String).toLocal()
          : null,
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

/// Structured response returned by the `record_attendance` RPC.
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

  /// Parses the JSONB map returned by `record_attendance` into a typed result.
  factory AttendanceRecordResult.fromMap(Map<String, dynamic> map) {
    // Safely read status flags and optional student details with fallbacks.
    return AttendanceRecordResult(
      success: (map['success'] as bool?) ?? false,
      code: (map['code'] as String?) ?? 'UNKNOWN',
      message: (map['message'] as String?) ?? 'Unable to record attendance.',
      studentName: map['student_name'] as String?,
      studentId: map['student_id'] as String?,
    );
  }
}
