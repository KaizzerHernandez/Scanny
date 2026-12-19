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

class AttendanceService {
  final SupabaseClient _client = SupabaseConfig.client;

  Future<AttendanceRecordResult> recordAttendance({
    required String eventId,
    required String studentId,
  }) async {
    final normalizedId = Validators.normalizeStudentId(studentId);
    try {
      final response = await _client.rpc(
        'record_attendance',
        params: {
          'p_event_id': eventId,
          'p_student_id': normalizedId,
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

  Stream<List<AttendanceModel>> watchStudentAttendance(String profileId) {
    return _client
        .from('attendance')
        .stream(primaryKey: ['id'])
        .eq('student_profile_id', profileId)
        .order('recorded_at', ascending: false)
        .asyncMap((_) => fetchStudentAttendance(profileId));
  }

  Future<List<AttendanceModel>> fetchEventAttendance(String eventId) async {
    final rows = await _client
        .from('attendance')
        .select('*, students(full_name, course, year_level)')
        .eq('event_id', eventId)
        .order('recorded_at', ascending: false);

    return (rows as List)
        .map((e) => AttendanceModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Stream<List<AttendanceModel>> watchEventAttendance(String eventId) {
    return _client
        .from('attendance')
        .stream(primaryKey: ['id'])
        .eq('event_id', eventId)
        .order('recorded_at', ascending: false)
        .asyncMap((_) => fetchEventAttendance(eventId));
  }

  Future<String> exportAttendanceCsv({
    required EventModel event,
    required List<AttendanceModel> records,
  }) async {
    final dateFmt = DateFormat('yyyy-MM-dd');
    final timeFmt = DateFormat('yyyy-MM-dd HH:mm:ss');

    final rows = <List<dynamic>>[
      ['Event', event.title],
      ['Date', dateFmt.format(event.eventDate)],
      ['Location', event.location],
      [],
      ['Student ID', 'Student Name', 'Course', 'Year Level', 'Status', 'Time Recorded'],
      ...records.map(
        (r) => [
          r.studentId,
          r.studentName ?? '',
          r.course ?? '',
          r.yearLevel ?? '',
          r.status.toUpperCase(),
          timeFmt.format(r.recordedAt),
        ],
      ),
    ];

    final csvData = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final safeTitle = event.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final fileName = 'attendance_${safeTitle}_${dateFmt.format(event.eventDate)}.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csvData);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: '${event.title} - Attendance Records',
    );

    return file.path;
  }
}
