import 'dart:io';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/attendance_model.dart';
import '../models/event_model.dart';
import '../supabase_config.dart';
import '../utils/validators.dart';

/// Records attendance via RPC, streams records, and exports CSV files.
class AttendanceService {
  final SupabaseClient _client = SupabaseConfig.client;

  /// Submits Time In or Time Out through the server-side `record_attendance` RPC.
  Future<AttendanceRecordResult> recordAttendance({
    required String eventId,
    required String studentId,
    String action = 'time_in',
  }) async {
    final normalizedId = Validators.normalizeStudentId(studentId);
    try {
      // Server validates officer role, open window, student existence, and duplicates.
      final response = await _client.rpc(
        'record_attendance',
        params: {
          'p_event_id': eventId,
          'p_student_id': normalizedId,
          'p_action': action,
        },
      );

      if (response is Map<String, dynamic>) {
        return AttendanceRecordResult.fromMap(response);
      }
      return const AttendanceRecordResult(
        success: false,
        code: 'UNKNOWN',
        message: 'Unexpected server response. Attendance was not recorded.',
      );
    } on SocketException {
      return const AttendanceRecordResult(
        success: false,
        code: 'NETWORK_ERROR',
        message: 'Connection failed. Attendance was not recorded.',
      );
    } on PostgrestException catch (e) {
      return AttendanceRecordResult(
        success: false,
        code: 'SERVER_ERROR',
        message: e.message.isNotEmpty
            ? e.message
            : 'Connection failed. Attendance was not recorded.',
      );
    } catch (_) {
      return const AttendanceRecordResult(
        success: false,
        code: 'CONNECTION_FAILED',
        message: 'Connection failed. Attendance was not recorded.',
      );
    }
  }

  /// Fetches personal attendance history for a student, joined with event details.
  Future<List<AttendanceModel>> fetchStudentAttendance(String profileId) async {
    final rows = await _client
        .from('attendance')
        .select('*, events(title, event_date, location)')
        .eq('student_profile_id', profileId)
        .order('recorded_at', ascending: false);

    return (rows as List)
        .map((e) => AttendanceModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Streams a student's attendance history (REST initial load + Realtime updates).
  Stream<List<AttendanceModel>> watchStudentAttendance(String profileId) async* {
    yield await fetchStudentAttendance(profileId);
    try {
      await for (final _ in _client
          .from('attendance')
          .stream(primaryKey: ['id'])
          .eq('student_profile_id', profileId)) {
        yield await fetchStudentAttendance(profileId);
      }
    } catch (_) {}
  }

  /// Fetches all attendance rows for an event and merges student names/courses.
  Future<List<AttendanceModel>> fetchEventAttendance(String eventId) async {
    final rows = await _client
        .from('attendance')
        .select()
        .eq('event_id', eventId)
        .order('recorded_at', ascending: false);

    final records = (rows as List).cast<Map<String, dynamic>>();
    if (records.isEmpty) return [];

    // Fetch matching `students` rows separately since `attendance` FKs `profiles`.
    final profileIds = records
        .map((r) => r['student_profile_id'] as String)
        .toSet()
        .toList();

    final studentsRows = await _client
        .from('students')
        .select('id, full_name, course, year_level')
        .inFilter('id', profileIds);

    final studentMap = <String, Map<String, dynamic>>{};
    for (final s in (studentsRows as List).cast<Map<String, dynamic>>()) {
      studentMap[s['id'] as String] = s;
    }

    return records.map((r) {
      final merged = Map<String, dynamic>.from(r);
      merged['students'] = studentMap[r['student_profile_id']];
      return AttendanceModel.fromMap(merged);
    }).toList();
  }

  /// Streams attendance records for an event (REST initial load + Realtime updates).
  Stream<List<AttendanceModel>> watchEventAttendance(String eventId) async* {
    yield await fetchEventAttendance(eventId);
    try {
      await for (final _ in _client
          .from('attendance')
          .stream(primaryKey: ['id'])
          .eq('event_id', eventId)) {
        yield await fetchEventAttendance(eventId);
      }
    } catch (_) {}
  }

  /// Builds a CSV file of an event's attendance and opens the OS share sheet.
  Future<String> exportAttendanceCsv({
    required EventModel event,
    required List<AttendanceModel> records,
  }) async {
    // Prepare date/time formatters for CSV cells.
    final dateFmt = DateFormat('yyyy-MM-dd');
    final timeFmt = DateFormat('yyyy-MM-dd HH:mm:ss');

    // Sort records by Program (BSIT, DIT, then others), Year Level, and Student Name.
    int programRank(String course) {
      final upper = course.trim().toUpperCase();
      if (upper == 'BSIT') return 0;
      if (upper == 'DIT') return 1;
      return 2;
    }

    final sorted = List<AttendanceModel>.from(records)
      ..sort((a, b) {
        final cA = (a.course ?? '').trim().toUpperCase();
        final cB = (b.course ?? '').trim().toUpperCase();
        final rankCmp = programRank(cA).compareTo(programRank(cB));
        if (rankCmp != 0) return rankCmp;
        final courseCmp = cA.compareTo(cB);
        if (courseCmp != 0) return courseCmp;
        final yearCmp = (a.yearLevel ?? '').compareTo(b.yearLevel ?? '');
        if (yearCmp != 0) return yearCmp;
        return (a.studentName ?? '').compareTo(b.studentName ?? '');
      });

    // Build header metadata rows followed by grouped Program & Year Level sections.
    final rows = <List<dynamic>>[
      ['Event', event.title],
      ['Date', dateFmt.format(event.eventDate)],
      ['Location', event.location],
    ];

    String? currentGroup;
    for (final r in sorted) {
      final program = (r.course ?? '').trim().isNotEmpty
          ? r.course!.trim().toUpperCase()
          : 'Unassigned';
      final year = (r.yearLevel ?? '').trim().isNotEmpty
          ? r.yearLevel!.trim()
          : 'Unspecified Year';
      final groupKey = '$program - $year';

      if (groupKey != currentGroup) {
        currentGroup = groupKey;
        rows.add([]);
        rows.add([groupKey]);
        rows.add([
          'Student ID',
          'Student Name',
          'Course',
          'Year Level',
          'Status',
          'Time In',
          'Time Out',
        ]);
      }

      rows.add([
        r.studentId,
        r.studentName ?? '',
        program,
        year,
        r.status.toUpperCase(),
        timeFmt.format(r.recordedAt),
        r.timeOutAt != null ? timeFmt.format(r.timeOutAt!) : '',
      ]);
    }

    // Serialize rows to CSV text and write to a temp file.
    final csvData = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final safeTitle = event.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final fileName = 'attendance_${safeTitle}_${dateFmt.format(event.eventDate)}.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csvData);

    // Open the native share dialog so the officer can save or send the CSV.
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: '${event.title} - Attendance Records',
    );

    return file.path;
  }
}
