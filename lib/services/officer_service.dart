import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../supabase_config.dart';

class OfficerService {
  final SupabaseClient _client = SupabaseConfig.client;

  Future<List<OfficerRequest>> fetchMyRequests(String profileId) async {
    final rows = await _client
        .from('officer_requests')
        .select()
        .eq('student_profile_id', profileId)
        .order('created_at', ascending: false);

    return (rows as List)
        .map((e) => OfficerRequest.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Stream<List<OfficerRequest>> watchMyRequests(String profileId) async* {
    yield await fetchMyRequests(profileId);
    try {
      await for (final rows in _client
          .from('officer_requests')
          .stream(primaryKey: ['id'])
          .eq('student_profile_id', profileId)
          .order('created_at', ascending: false)) {
        yield rows.map(OfficerRequest.fromMap).toList();
      }
    } catch (_) {}
  }

  Future<void> submitRequest({
    required String requestedPosition,
    required String reason,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw Exception('Not signed in.');

    await _client.from('officer_requests').insert({
      'student_profile_id': userId,
      'requested_position': requestedPosition.trim(),
      'reason': reason.trim(),
      'status': 'pending',
    });
  }

  Future<List<OfficerRequest>> fetchAllRequests() async {
    final rows = await _client
        .from('officer_requests')
        .select()
        .order('created_at', ascending: false);

    final requests = (rows as List).cast<Map<String, dynamic>>();
    if (requests.isEmpty) return [];

    final profileIds = requests
        .map((r) => r['student_profile_id'] as String)
        .toSet()
        .toList();

    final studentsRows = await _client
        .from('students')
        .select()
        .inFilter('id', profileIds);

    final studentMap = <String, Map<String, dynamic>>{};
    for (final s in (studentsRows as List).cast<Map<String, dynamic>>()) {
      studentMap[s['id'] as String] = s;
    }

    return requests.map((r) {
      final merged = Map<String, dynamic>.from(r);
      merged['students'] = studentMap[r['student_profile_id']];
      return OfficerRequest.fromMap(merged);
    }).toList();
  }

  Stream<List<OfficerRequest>> watchAllRequests() async* {
    yield await fetchAllRequests();
    try {
      await for (final _ in _client
          .from('officer_requests')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false)) {
        yield await fetchAllRequests();
      }
    } catch (_) {}
  }

  Future<void> reviewRequest({
    required String requestId,
    required String decision,
  }) async {
    await _client.rpc(
      'review_officer_request',
      params: {
        'p_request_id': requestId,
        'p_decision': decision,
      },
    );
  }

  Future<List<AppUser>> fetchOfficers() async {
    final profiles = await _client
        .from('profiles')
        .select()
        .eq('role', 'officer')
        .order('full_name', ascending: true);

    final list = (profiles as List).cast<Map<String, dynamic>>();
    if (list.isEmpty) return [];

    final ids = list.map((p) => p['id'] as String).toList();
    final students = await _client
        .from('students')
        .select()
        .inFilter('id', ids);

    final studentMap = <String, Map<String, dynamic>>{};
    for (final s in (students as List).cast<Map<String, dynamic>>()) {
      studentMap[s['id'] as String] = s;
    }

    return list
        .map((p) => AppUser.fromMaps(profile: p, student: studentMap[p['id']]))
        .toList();
  }

  Stream<List<AppUser>> watchOfficers() async* {
    yield await fetchOfficers();
    try {
      await for (final _ in _client
          .from('profiles')
          .stream(primaryKey: ['id'])
          .eq('role', 'officer')) {
        yield await fetchOfficers();
      }
    } catch (_) {}
  }

  Future<void> revokeOfficerAccess(String profileId) async {
    await _client.rpc(
      'revoke_officer_access',
      params: {'p_profile_id': profileId},
    );
  }
}
