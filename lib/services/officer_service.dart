import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../supabase_config.dart';

/// Handles officer access requests, approvals, and revocation.
class OfficerService {
  final SupabaseClient _client = SupabaseConfig.client;

  /// Fetches officer access requests submitted by a specific student.
  Future<List<OfficerRequest>> fetchMyRequests(String profileId) async {
    // Query `officer_requests` filtered by the student's profile ID.
    final rows = await _client
        .from('officer_requests')
        .select()
        .eq('student_profile_id', profileId)
        .order('created_at', ascending: false);

    return (rows as List)
        .map((e) => OfficerRequest.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Streams the student's own officer requests (REST initial load + Realtime).
  Stream<List<OfficerRequest>> watchMyRequests(String profileId) async* {
    // Emit initial requests via REST, then listen for Realtime updates.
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

  /// Submits a new pending officer access request for the signed-in student.
  Future<void> submitRequest({
    required String requestedPosition,
    required String reason,
  }) async {
    // Verify user is signed in, then insert a `pending` request row.
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw Exception('Not signed in.');

    await _client.from('officer_requests').insert({
      'student_profile_id': userId,
      'requested_position': requestedPosition.trim(),
      'reason': reason.trim(),
      'status': 'pending',
    });
  }

  /// Admin-only: fetches all officer requests merged with applicant student info.
  Future<List<OfficerRequest>> fetchAllRequests() async {
    // Fetch all requests newest-first.
    final rows = await _client
        .from('officer_requests')
        .select()
        .order('created_at', ascending: false);

    final requests = (rows as List).cast<Map<String, dynamic>>();
    if (requests.isEmpty) return [];

    // Batch-fetch matching `students` rows for applicant names and IDs.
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

    // Merge student info into each request map before parsing.
    return requests.map((r) {
      final merged = Map<String, dynamic>.from(r);
      merged['students'] = studentMap[r['student_profile_id']];
      return OfficerRequest.fromMap(merged);
    }).toList();
  }

  /// Admin-only: streams all officer requests (REST initial load + Realtime).
  Stream<List<OfficerRequest>> watchAllRequests() async* {
    // Emit initial list via REST, then refresh whenever `officer_requests` changes.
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

  /// Admin-only: approves or rejects a request via `review_officer_request` RPC.
  Future<void> reviewRequest({
    required String requestId,
    required String decision,
  }) async {
    // Call server-side RPC which validates admin role and updates profile role.
    await _client.rpc(
      'review_officer_request',
      params: {
        'p_request_id': requestId,
        'p_decision': decision,
      },
    );
  }

  /// Admin-only: fetches all users with `role = 'officer'` and their student info.
  Future<List<AppUser>> fetchOfficers() async {
    // Query profiles with officer role sorted alphabetically.
    final profiles = await _client
        .from('profiles')
        .select()
        .eq('role', 'officer')
        .order('full_name', ascending: true);

    final list = (profiles as List).cast<Map<String, dynamic>>();
    if (list.isEmpty) return [];

    // Fetch matching `students` records so Student ID and course can be shown.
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

  /// Admin-only: streams active officers (REST initial load + Realtime).
  Stream<List<AppUser>> watchOfficers() async* {
    // Emit initial officer list, then refresh on `profiles` Realtime events.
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

  /// Admin-only: revokes officer access and reverts the account to `student`.
  Future<void> revokeOfficerAccess(String profileId) async {
    // Call server-side RPC to downgrade role and mark approved request revoked.
    await _client.rpc(
      'revoke_officer_access',
      params: {'p_profile_id': profileId},
    );
  }
}
