import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/event_model.dart';
import '../supabase_config.dart';

/// Manages event CRUD and realtime event streams in Supabase.
class EventService {
  final SupabaseClient _client = SupabaseConfig.client;

  /// Emits all events immediately via REST, then listens for Realtime table updates.
  Stream<List<EventModel>> watchEvents() async* {
    // Emit initial events from REST first.
    yield await fetchEvents();
    // Subscribe to Realtime changes on `events` ordered by start time.
    try {
      await for (final rows in _client
          .from('events')
          .stream(primaryKey: ['id'])
          .order('start_time', ascending: true)) {
        yield rows.map(EventModel.fromMap).toList();
      }
    } catch (_) {}
  }

  /// Fetches all events ordered by start time.
  Future<List<EventModel>> fetchEvents() async {
    // Query all event rows and map them to EventModel.
    final rows = await _client
        .from('events')
        .select()
        .order('start_time', ascending: true);
    return (rows as List)
        .map((e) => EventModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetches a single event by ID (used to re-check fresh server data before scanning).
  Future<EventModel?> fetchEventById(String eventId) async {
    // Query the event row by primary key; return null if missing.
    final row = await _client
        .from('events')
        .select()
        .eq('id', eventId)
        .maybeSingle();
    if (row == null) return null;
    return EventModel.fromMap(row);
  }

  /// Inserts a new event created by an officer or admin.
  Future<void> createEvent(EventModel event) async {
    // Attach current user ID as `created_by` and insert into `events`.
    final userId = _client.auth.currentUser?.id;
    await _client
        .from('events')
        .insert(event.toInsertMap(createdBy: userId));
  }

  /// Updates an existing event's details and attendance window.
  Future<void> updateEvent(EventModel event) async {
    // Update the matching row in `events` by ID.
    await _client
        .from('events')
        .update(event.toInsertMap())
        .eq('id', event.id);
  }

  /// Deletes an event and its cascading attendance records.
  Future<void> deleteEvent(String eventId) async {
    // Delete the event row from `events`.
    await _client.from('events').delete().eq('id', eventId);
  }
}
