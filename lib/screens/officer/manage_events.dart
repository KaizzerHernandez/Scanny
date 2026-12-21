import 'package:flutter/material.dart';
import '../../models/event_model.dart';
import '../../services/event_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/error_widget.dart';
import '../../widgets/event_card.dart';
import '../../widgets/loading_widget.dart';
import 'event_form.dart';

/// Officer screen to list, create, edit, and delete events.
class ManageEventsScreen extends StatelessWidget {
  const ManageEventsScreen({super.key});

  /// Prompts for confirmation before deleting an event and its attendance rows.
  Future<void> _confirmDelete(
    BuildContext context,
    EventService service,
    EventModel event,
  ) async {
    // Show confirmation dialog before permanent deletion.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text('Delete "${event.title}"? This also removes its attendance records.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    // Delete event from Supabase only if confirmed.
    if (confirmed == true) {
      await service.deleteEvent(event.id);
    }
  }

  /// Builds the realtime list of events with create, edit, and delete controls.
  @override
  Widget build(BuildContext context) {
    // Initialize EventService for streaming and deletion.
    final eventService = EventService();

    // Render event list with FAB to open EventFormScreen.
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Manage Events'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const EventFormScreen()),
          );
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Event'),
      ),
      body: StreamBuilder<List<EventModel>>(
        stream: eventService.watchEvents(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingWidget(message: 'Loading events...');
          }
          if (snapshot.hasError) {
            return const AppErrorWidget(message: 'Failed to load events.');
          }

          final events = (snapshot.data ?? []).reversed.toList();
          if (events.isEmpty) {
            return const Center(
              child: Text(
                'No events yet. Tap "New Event" to create one.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: events.length,
            itemBuilder: (context, index) {
              final event = events[index];
              return EventCard(
                event: event,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => EventFormScreen(existingEvent: event),
                    ),
                  );
                },
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EventFormScreen(existingEvent: event),
                        ),
                      );
                    } else if (value == 'delete') {
                      _confirmDelete(context, eventService, event);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete',
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
