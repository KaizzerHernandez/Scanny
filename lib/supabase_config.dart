import 'package:supabase_flutter/supabase_flutter.dart';

/// Holds Supabase project credentials and client initialization.
class SupabaseConfig {
  static const String url = 'https://fhjkyxupsibyshwegytb.supabase.co';
  static const String publishableKey =
      'sb_publishable_JcZuMSYxLF8Sf3kZddJMXw_Lk1yn0X0';

  /// Initializes the global Supabase client before `runApp`.
  static Future<void> initialize() async {
    // Connect the SDK to the configured Supabase project.
    await Supabase.initialize(
      url: url,
      publishableKey: publishableKey,
    );
  }

  /// Shorthand accessor for the initialized Supabase client.
  static SupabaseClient get client => Supabase.instance.client;
}
