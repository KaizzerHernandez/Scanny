import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../supabase_config.dart';
import '../utils/validators.dart';

/// Handles Supabase authentication, registration, and profile updates.
class AuthService {
  final SupabaseClient _client = SupabaseConfig.client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentAuthUser => _client.auth.currentUser;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// Loads the signed-in user's `profiles` and `students` rows.
  Future<AppUser?> fetchCurrentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    // Fetch role/account info first, then academic details from `students`.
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

  /// Emits the current user immediately via REST, then listens for Realtime role updates.
  Stream<AppUser?> watchCurrentUser() async* {
    // Emit null immediately if no user is signed in.
    final user = _client.auth.currentUser;
    if (user == null) {
      yield null;
      return;
    }

    // Load initial profile via REST so UI does not wait on Realtime handshake.
    yield await fetchCurrentUser();

    // Listen for live profile updates (e.g., role promotion or revocation).
    try {
      await for (final rows in _client
          .from('profiles')
          .stream(primaryKey: ['id'])
          .eq('id', user.id)) {
        if (rows.isEmpty) {
          yield null;
          continue;
        }
        // Re-fetch student details and emit updated AppUser.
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

  /// Signs in an existing user with email and password.
  Future<void> login({
    required String email,
    required String password,
  }) async {
    // Call Supabase password sign-in and rethrow AuthException as a clean message.
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  /// Validates Student ID uniqueness, then creates the Auth user (trigger creates profile/student).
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
      // Check uniqueness via RPC before creating the Auth account.
      final isAvailable = await _client.rpc<bool>(
        'is_student_id_available',
        params: {'p_student_id': normalizedId},
      );

      if (!isAvailable) {
        throw Exception('This Student ID is already registered.');
      }

      // Metadata is read by `handle_new_user()` trigger to populate `profiles` & `students`.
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

  /// Updates editable profile fields (`full_name`, `course`, `year_level`) for the signed-in user.
  Future<void> updateProfile({
    required String fullName,
    required String course,
    required String yearLevel,
  }) async {
    // Ensure a user is signed in before updating both tables.
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Not signed in.');

    // Update display name in `profiles`.
    await _client
        .from('profiles')
        .update({'full_name': fullName.trim()})
        .eq('id', user.id);

    // Update academic details in `students`.
    await _client
        .from('students')
        .update({
          'full_name': fullName.trim(),
          'course': course.trim(),
          'year_level': yearLevel.trim(),
        })
        .eq('id', user.id);
  }

  /// Signs out the current user from Supabase Auth.
  Future<void> logout() async {
    // Clear the active session and notify `authStateChanges`.
    await _client.auth.signOut();
  }
}
