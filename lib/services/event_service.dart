import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/event_model.dart';
import '../supabase_config.dart';

class EventService {
  final SupabaseClient _client = SupabaseConfig.client;

  Stream<List<EventModel>> watchEvents() async* {
    yield await fetchEvents();
    try {
      await for (final rows in _client
          .from('events')
          .stream(primaryKey: ['id'])
          .order('start_time', ascending: true)) {
        yield rows.map(EventModel.fromMap).toList();
      }
    } catch (_) {}
  }

  Future<List<EventModel>> fetchEvents() async {
    final rows = await _client
        .from('events')
        .select()
        .order('start_time', ascending: true);
    return (rows as List)
        .map((e) => EventModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<EventModel?> fetchEventById(String eventId) async {
    final row = await _client
        .from('events')
        .select()
        .eq('id', eventId)
        .maybeSingle();
    if (row == null) return null;
    return EventModel.fromMap(row);
  }

  Future<void> createEvent(EventModel event) async {
    final userId = _client.auth.currentUser?.id;
    await _client
        .from('events')
        .insert(event.toInsertMap(createdBy: userId));
  }

  Future<void> updateEvent(EventModel event) async {
    await _client
        .from('events')
        .update(event.toInsertMap())
        .eq('id', event.id);
  }

  Future<void> deleteEvent(String eventId) async {
    await _client.from('events').delete().eq('id', eventId);
  }
}
