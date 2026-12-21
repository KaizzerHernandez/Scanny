import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/attendance_model.dart';
import '../../models/event_model.dart';
import '../../models/user_model.dart';
import '../../services/attendance_service.dart';
import '../../services/event_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/error_widget.dart';
import '../../widgets/event_card.dart';
import '../../widgets/loading_widget.dart';
import 'events_screen.dart';

/// Student home dashboard showing upcoming events and recent attendance.
class StudentHomeScreen extends StatelessWidget {
  final AppUser user;

  const StudentHomeScreen({super.key, required this.user});

  /// Builds the student welcome banner, upcoming events, and recent attendance.
  @override
  Widget build(BuildContext context) {
    // Initialize event and attendance services for live streams.
    final eventService = EventService();
    final attendanceService = AttendanceService();

    // Render scrollable dashboard with pull-to-refresh.
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('iBITS Attendance'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: () async {},
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome, ${user.fullName}!',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${user.studentId} • ${user.course} (${user.yearLevel})',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Upcoming & Ongoing Events',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            StreamBuilder<List<EventModel>>(
              stream: eventService.watchEvents(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingWidget();
                }
                if (snapshot.hasError) {
                  return AppErrorWidget(message: 'Failed to load events.');
                }

                final events = (snapshot.data ?? [])
                    .where((e) => e.timeStatus != EventTimeStatus.past)
                    .take(3)
                    .toList();

                if (events.isEmpty) {
                  return const Card(
                    elevation: 0,
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No upcoming or ongoing events right now.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  );
                }

                return Column(
                  children: events
                      .map(
                        (event) => EventCard(
                          event: event,
                          onTap: () => showEventDetailsSheet(context, event),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 20),
            const Text(
              'Latest Attendance Activity',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            StreamBuilder<List<AttendanceModel>>(
              stream: attendanceService.watchStudentAttendance(user.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingWidget();
                }
                if (snapshot.hasError) {
                  return AppErrorWidget(
                    message: 'Failed to load attendance activity.',
                  );
                }

                final records = (snapshot.data ?? []).take(5).toList();
                if (records.isEmpty) {
                  return const Card(
                    elevation: 0,
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No attendance records yet.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  );
                }

                final fmt = DateFormat('MMM d, yyyy • h:mm a');
                return Column(
                  children: records.map((record) {
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFDCFCE7),
                          child: Icon(
                            Icons.check_circle,
                            color: AppColors.success,
                          ),
                        ),
                        title: Text(
                          record.eventTitle ?? 'Event',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(fmt.format(record.recordedAt)),
                        trailing: Text(
                          record.status.toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.success,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
