import 'package:flutter/material.dart';
import '../../models/event_model.dart';
import '../../models/user_model.dart';
import '../../services/event_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/event_card.dart';
import '../../widgets/loading_widget.dart';
import '../admin/manage_officers.dart';
import '../admin/officer_requests.dart';
import 'event_form.dart';

/// Officer/Admin home screen with scan shortcut and open events list.
class OfficerHomeScreen extends StatelessWidget {
  final AppUser user;
  final VoidCallback onGoToScan;
  final VoidCallback onGoToEvents;

  const OfficerHomeScreen({
    super.key,
    required this.user,
    required this.onGoToScan,
    required this.onGoToEvents,
  });

  /// Builds the officer overview, quick shortcuts, admin controls, and open events.
  @override
  Widget build(BuildContext context) {
    // Initialize EventService to stream currently open events.
    final eventService = EventService();

    // Render officer banner, optional admin card, and open events list.
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          user.role == UserRole.admin ? 'iBITS Admin / Officer' : 'iBITS Officer',
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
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
                  'Officer Mode • ${user.fullName}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Role: ${user.role.label}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onGoToScan,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                        ),
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Scan Attendance'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const EventFormScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('New Event'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (user.role == UserRole.admin) ...[
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'Admin Controls',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.pending_actions_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Officer Access Requests'),
                    subtitle: const Text('Review pending student applications'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const OfficerRequestsScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.manage_accounts_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Manage Officers'),
                    subtitle: const Text('View or revoke officer access'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ManageOfficersScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Events Accepting Attendance',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              TextButton(
                onPressed: onGoToEvents,
                child: const Text('See All'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<List<EventModel>>(
            stream: eventService.watchEvents(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const LoadingWidget();
              }

              final allEvents = snapshot.data ?? [];
              final openEvents =
                  allEvents.where((e) => e.isAttendanceOpen).toList();

              if (openEvents.isEmpty) {
                return const Card(
                  elevation: 0,
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No events are currently accepting attendance.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                );
              }

              return Column(
                children: openEvents
                    .map(
                      (e) => EventCard(
                        event: e,
                        onTap: onGoToScan,
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
