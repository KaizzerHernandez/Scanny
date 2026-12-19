import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../supabase_config.dart';
import '../utils/validators.dart';

class AuthService {
  final SupabaseClient _client = SupabaseConfig.client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentAuthUser => _client.auth.currentUser;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<AppUser?> fetchCurrentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final profile = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (profile == null) return null;

    final student = await _client
        .from('students')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    return AppUser.fromMaps(profile: profile, student: student);
  }

  Stream<AppUser?> watchCurrentUser() async* {
    final user = _client.auth.currentUser;
    if (user == null) {
      yield null;
      return;
    }

    yield await fetchCurrentUser();

    try {
      await for (final rows in _client
          .from('profiles')
          .stream(primaryKey: ['id'])
          .eq('id', user.id)) {
        if (rows.isEmpty) {
          yield null;
          continue;
        }
        final profile = rows.first;
        final student = await _client
            .from('students')
            .select()
            .eq('id', user.id)
            .maybeSingle();
        yield AppUser.fromMaps(profile: profile, student: student);
      }
    } catch (_) {
      // Keep the initial REST-loaded profile if Realtime stream disconnects.
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  Future<AuthResponse> register({
    required String studentId,
    required String fullName,
    required String course,
    required String yearLevel,
    required String email,
    required String password,
  }) async {
    final normalizedId = Validators.normalizeStudentId(studentId);
    final formatError = Validators.validateStudentId(normalizedId);
    if (formatError != null) {
      throw Exception(formatError);
    }

    try {
      final isAvailable = await _client.rpc<bool>(
        'is_student_id_available',
        params: {'p_student_id': normalizedId},
      );

      if (!isAvailable) {
        throw Exception('This Student ID is already registered.');
      }

      return await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'student_id': normalizedId,
          'full_name': fullName.trim(),
          'course': course.trim(),
          'year_level': yearLevel.trim(),
        },
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') {
        throw Exception(
          'Database setup is incomplete. Please run ibits_org_attendance_supabase.sql in your Supabase SQL Editor.',
        );
      }
      throw Exception(e.message);
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  Future<void> updateProfile({
    required String fullName,
    required String course,
    required String yearLevel,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Not signed in.');

    await _client
        .from('profiles')
        .update({'full_name': fullName.trim()})
        .eq('id', user.id);

    await _client
        .from('students')
        .update({
          'full_name': fullName.trim(),
          'course': course.trim(),
          'year_level': yearLevel.trim(),
        })
        .eq('id', user.id);
  }

  Future<void> logout() async {
    await _client.auth.signOut();
  }
}
