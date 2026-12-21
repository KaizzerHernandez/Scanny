import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/event_model.dart';
import '../../services/event_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/error_widget.dart';
import '../../widgets/event_card.dart';
import '../../widgets/loading_widget.dart';

/// Opens a bottom sheet showing full event details and attendance window.
void showEventDetailsSheet(BuildContext context, EventModel event) {
  // Format event date and time ranges for display.
  final dateFmt = DateFormat('EEEE, MMM d, yyyy');
  final timeFmt = DateFormat('h:mm a');

  // Show modal bottom sheet with schedule, location, and description.
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.calendar_today,
              text: dateFmt.format(event.eventDate),
            ),
            _DetailRow(
              icon: Icons.schedule,
              text:
                  'Event: ${timeFmt.format(event.startTime)} - ${timeFmt.format(event.endTime)}',
            ),
            _DetailRow(
              icon: Icons.how_to_reg_outlined,
              text:
                  'Attendance Window: ${timeFmt.format(event.attendanceOpenTime)} - ${timeFmt.format(event.attendanceCloseTime)}',
            ),
            _DetailRow(
              icon: Icons.location_on_outlined,
              text: event.location,
            ),
            if (event.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Description',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                event.description,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _DetailRow({required this.icon, required this.text});

  /// Builds a single icon-and-text detail row inside the event sheet.
  @override
  Widget build(BuildContext context) {
    // Lay out icon beside wrapping detail text.
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tabbed events view splitting events into Upcoming, Ongoing, and Past.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  /// Builds the 3-tab Upcoming, Ongoing, and Past events view.
  @override
  Widget build(BuildContext context) {
    final eventService = EventService();

    // Group streamed events into Upcoming, Ongoing, and Past tabs.
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Events'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Ongoing'),
              Tab(text: 'Past'),
            ],
          ),
        ),
        body: StreamBuilder<List<EventModel>>(
          stream: eventService.watchEvents(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const LoadingWidget(message: 'Loading events...');
            }
            if (snapshot.hasError) {
              return const AppErrorWidget(message: 'Unable to load events.');
            }

            final allEvents = snapshot.data ?? [];
            final upcoming = allEvents
                .where((e) => e.timeStatus == EventTimeStatus.upcoming)
                .toList();
            final ongoing = allEvents
                .where((e) => e.timeStatus == EventTimeStatus.ongoing)
                .toList();
            final past = allEvents
                .where((e) => e.timeStatus == EventTimeStatus.past)
                .toList()
                .reversed
                .toList();

            return TabBarView(
              children: [
                _EventList(events: upcoming, emptyText: 'No upcoming events.'),
                _EventList(events: ongoing, emptyText: 'No ongoing events.'),
                _EventList(events: past, emptyText: 'No past events.'),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EventList extends StatelessWidget {
  final List<EventModel> events;
  final String emptyText;

  const _EventList({required this.events, required this.emptyText});

  /// Builds a scrollable list of event cards or an empty-state label.
  @override
  Widget build(BuildContext context) {
    // Show centered empty text if this tab has no events.
    if (events.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        return EventCard(
          event: event,
          onTap: () => showEventDetailsSheet(context, event),
        );
      },
    );
  }
}
