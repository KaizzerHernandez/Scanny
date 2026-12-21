import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models/user_model.dart';
import 'screens/auth/login_screen.dart';
import 'services/auth_service.dart';
import 'utils/app_colors.dart';
import 'widgets/app_navigation.dart';
import 'widgets/error_widget.dart';
import 'widgets/loading_widget.dart';

/// Root widget that configures the app theme and auth routing.
class IbitsAttendanceApp extends StatelessWidget {
  const IbitsAttendanceApp({super.key});

  /// Builds the MaterialApp with global theme and `_AuthGate` home.
  @override
  Widget build(BuildContext context) {
    // Configure Material 3 theme and route initial screen to auth gate.
    return MaterialApp(
      title: 'Scanny',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
      ),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  final _authService = AuthService();

  /// Listens to auth state and profile streams to pick the active root screen.
  @override
  Widget build(BuildContext context) {
    // Watch Supabase auth state changes (sign-in, sign-out, token refresh).
    return StreamBuilder<AuthState>(
      stream: _authService.authStateChanges,
      builder: (context, authSnapshot) {
        // Resolve the active session from stream data or cached session.
        final session =
            authSnapshot.data?.session ?? _authService.currentSession;

        // Show LoginScreen whenever there is no active session.
        if (session == null) {
          return const LoginScreen();
        }

        // Load and stream the signed-in user's profile and role.
        return StreamBuilder<AppUser?>(
          stream: _authService.watchCurrentUser(),
          builder: (context, userSnapshot) {
            // Show loading spinner while waiting for initial profile data.
            if (userSnapshot.connectionState == ConnectionState.waiting &&
                !userSnapshot.hasData) {
              return const Scaffold(
                body: LoadingWidget(message: 'Loading...'),
              );
            }

            // Show error screen with retry if loading profile failed.
            if (userSnapshot.hasError) {
              return Scaffold(
                body: AppErrorWidget(
                  message: 'Unable to load your profile: ${userSnapshot.error}',
                  onRetry: () => setState(() {}),
                ),
              );
            }

            // Handle missing profile row by offering logout to reset session.
            final user = userSnapshot.data;
            if (user == null) {
              return Scaffold(
                body: AppErrorWidget(
                  message: 'Profile not found.',
                  onRetry: () => _authService.logout(),
                ),
              );
            }

            // Render main role-based navigation once user profile is ready.
            return AppNavigation(user: user);
          },
        );
      },
    );
  }
}
