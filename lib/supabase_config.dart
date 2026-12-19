import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static const String url = 'https://fhjkyxupsibyshwegytb.supabase.co';
  static const String publishableKey =
      'sb_publishable_JcZuMSYxLF8Sf3kZddJMXw_Lk1yn0X0';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: url,
      publishableKey: publishableKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}
