enum EventTimeStatus { upcoming, ongoing, past }

enum AttendanceWindowStatus { notYetOpen, open, closed }

/// Represents an iBITS ORG event and its attendance window.
class EventModel {
  final String id;
  final String title;
  final String location;
  final String description;
  final DateTime eventDate;
  final DateTime startTime;
  final DateTime endTime;
  final DateTime attendanceOpenTime;
  final DateTime attendanceCloseTime;
  final String? createdBy;

  const EventModel({
    required this.id,
    required this.title,
    required this.location,
    required this.description,
    required this.eventDate,
    required this.startTime,
    required this.endTime,
    required this.attendanceOpenTime,
    required this.attendanceCloseTime,
    this.createdBy,
  });

  /// Parses a Supabase `events` row and converts timestamps to local time.
  factory EventModel.fromMap(Map<String, dynamic> map) {
    // Parse date and convert UTC timestamps to device local time.
    return EventModel(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      eventDate: DateTime.parse(map['event_date'] as String),
      startTime: DateTime.parse(map['start_time'] as String).toLocal(),
      endTime: DateTime.parse(map['end_time'] as String).toLocal(),
      attendanceOpenTime:
          DateTime.parse(map['attendance_open_time'] as String).toLocal(),
      attendanceCloseTime:
          DateTime.parse(map['attendance_close_time'] as String).toLocal(),
      createdBy: map['created_by'] as String?,
    );
  }

  /// Serializes this event into a UTC-normalized map for insert/update.
  Map<String, dynamic> toInsertMap({String? createdBy}) {
    // Format date as `YYYY-MM-DD` for Postgres DATE column.
    final dateStr =
        '${eventDate.year.toString().padLeft(4, '0')}-${eventDate.month.toString().padLeft(2, '0')}-${eventDate.day.toString().padLeft(2, '0')}';
    // Convert all DateTime values to UTC ISO-8601 strings.
    return {
      'title': title.trim(),
      'location': location.trim(),
      'description': description.trim(),
      'event_date': dateStr,
      'start_time': startTime.toUtc().toIso8601String(),
      'end_time': endTime.toUtc().toIso8601String(),
      'attendance_open_time': attendanceOpenTime.toUtc().toIso8601String(),
      'attendance_close_time': attendanceCloseTime.toUtc().toIso8601String(),
      'created_by': ?createdBy,
    };
  }

  /// Classifies the event as upcoming, ongoing, or past.
  EventTimeStatus get timeStatus {
    final now = DateTime.now();
    // Keep the event in "ongoing" while its attendance window is still open.
    if (isAttendanceOpen) return EventTimeStatus.ongoing;
    // Mark as past only after both event end and attendance close have passed.
    if (now.isAfter(endTime) && now.isAfter(attendanceCloseTime)) {
      return EventTimeStatus.past;
    }
    // Otherwise check whether the event has started yet.
    if (now.isBefore(startTime)) return EventTimeStatus.upcoming;
    return EventTimeStatus.ongoing;
  }

  /// Evaluates whether attendance is not yet open, open, or closed.
  AttendanceWindowStatus get attendanceWindowStatus {
    final now = DateTime.now();
    // Compare current time against attendance open/close boundaries.
    if (now.isBefore(attendanceOpenTime)) {
      return AttendanceWindowStatus.notYetOpen;
    }
    if (now.isAfter(attendanceCloseTime)) {
      return AttendanceWindowStatus.closed;
    }
    return AttendanceWindowStatus.open;
  }

  /// Returns `true` when the attendance window is currently open.
  bool get isAttendanceOpen =>
      attendanceWindowStatus == AttendanceWindowStatus.open;
}
