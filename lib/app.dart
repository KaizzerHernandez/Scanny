import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models/user_model.dart';
import 'screens/auth/login_screen.dart';
import 'services/auth_service.dart';
import 'utils/app_colors.dart';
import 'widgets/app_navigation.dart';
import 'widgets/error_widget.dart';
import 'widgets/loading_widget.dart';

class IbitsAttendanceApp extends StatelessWidget {
  const IbitsAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'iBITS ORG Attendance',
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: _authService.authStateChanges,
      builder: (context, authSnapshot) {
        final session =
            authSnapshot.data?.session ?? _authService.currentSession;

        if (session == null) {
          return const LoginScreen();
        }

        return StreamBuilder<AppUser?>(
          stream: _authService.watchCurrentUser(),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting &&
                !userSnapshot.hasData) {
              return const Scaffold(
                body: LoadingWidget(message: 'Loading your profile...'),
              );
            }

            if (userSnapshot.hasError) {
              return Scaffold(
                body: AppErrorWidget(
                  message: 'Unable to load your profile: ${userSnapshot.error}',
                  onRetry: () => setState(() {}),
                ),
              );
            }

            final user = userSnapshot.data;
            if (user == null) {
              return Scaffold(
                body: AppErrorWidget(
                  message:
                      'Profile not found. Please ensure the database setup SQL script has been run.',
                  onRetry: () => _authService.logout(),
                ),
              );
            }

            return AppNavigation(user: user);
          },
        );
      },
    );
  }
}
