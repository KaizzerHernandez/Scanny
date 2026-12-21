import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/attendance_model.dart';
import '../../models/user_model.dart';
import '../../services/attendance_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/error_widget.dart';
import '../../widgets/loading_widget.dart';

/// Displays the signed-in student's personal attendance records.
class AttendanceHistoryScreen extends StatelessWidget {
  final AppUser user;

  const AttendanceHistoryScreen({super.key, required this.user});

  /// Builds the student's realtime attendance history list.
  @override
  Widget build(BuildContext context) {
    // Initialize service and date/time formatters.
    final attendanceService = AttendanceService();
    final dateFmt = DateFormat('MMM d, yyyy');
    final timeFmt = DateFormat('h:mm a');

    // Stream student's attendance records and render list cards.
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Attendance History'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<AttendanceModel>>(
        stream: attendanceService.watchStudentAttendance(user.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingWidget(message: 'Loading attendance history...');
          }
          if (snapshot.hasError) {
            return const AppErrorWidget(
              message: 'Failed to load attendance history.',
            );
          }

          final records = snapshot.data ?? [];
          if (records.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'You have no recorded attendance yet.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            itemBuilder: (context, index) {
              final record = records[index];
              final eventDateText = record.eventDate != null
                  ? dateFmt.format(record.eventDate!)
                  : dateFmt.format(record.recordedAt);

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFDCFCE7),
                    child: Icon(
                      Icons.verified_outlined,
                      color: AppColors.success,
                    ),
                  ),
                  title: Text(
                    record.eventTitle ?? 'Event',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Event Date: $eventDateText\nTime In: ${dateFmt.format(record.recordedAt)} at ${timeFmt.format(record.recordedAt)}${record.timeOutAt != null ? '\nTime Out: ${dateFmt.format(record.timeOutAt!)} at ${timeFmt.format(record.timeOutAt!)}' : ''}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      record.status.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
