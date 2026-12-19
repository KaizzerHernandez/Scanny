enum EventTimeStatus { upcoming, ongoing, past }

enum AttendanceWindowStatus { notYetOpen, open, closed }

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

  factory EventModel.fromMap(Map<String, dynamic> map) {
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

  Map<String, dynamic> toInsertMap({String? createdBy}) {
    final dateStr =
        '${eventDate.year.toString().padLeft(4, '0')}-${eventDate.month.toString().padLeft(2, '0')}-${eventDate.day.toString().padLeft(2, '0')}';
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

  EventTimeStatus get timeStatus {
    final now = DateTime.now();
    if (isAttendanceOpen) return EventTimeStatus.ongoing;
    if (now.isAfter(endTime) && now.isAfter(attendanceCloseTime)) {
      return EventTimeStatus.past;
    }
    if (now.isBefore(startTime)) return EventTimeStatus.upcoming;
    return EventTimeStatus.ongoing;
  }

  AttendanceWindowStatus get attendanceWindowStatus {
    final now = DateTime.now();
    if (now.isBefore(attendanceOpenTime)) {
      return AttendanceWindowStatus.notYetOpen;
    }
    if (now.isAfter(attendanceCloseTime)) {
      return AttendanceWindowStatus.closed;
    }
    return AttendanceWindowStatus.open;
  }

  bool get isAttendanceOpen =>
      attendanceWindowStatus == AttendanceWindowStatus.open;
}
