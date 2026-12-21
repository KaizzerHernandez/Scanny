import 'package:flutter/material.dart';
import 'app.dart';
import 'supabase_config.dart';

/// Entry point: initializes Supabase and launches the app.
Future<void> main() async {
  // Ensure Flutter engine bindings are ready before async plugin setup.
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize the Supabase client with project URL and publishable key.
  await SupabaseConfig.initialize();
  // Mount the root widget tree.
  runApp(const IbitsAttendanceApp());
}
