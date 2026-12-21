import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../screens/officer/attendance_records.dart';
import '../screens/officer/manage_events.dart';
import '../screens/officer/officer_home.dart';
import '../screens/officer/scan_screen.dart';
import '../screens/student/attendance_history.dart';
import '../screens/student/events_screen.dart';
import '../screens/student/student_home.dart';
import '../screens/student/student_profile.dart';
import '../utils/app_colors.dart';

/// Bottom navigation shell with Student Mode and Officer Mode switching.
class AppNavigation extends StatefulWidget {
  final AppUser user;

  const AppNavigation({super.key, required this.user});

  @override
  State<AppNavigation> createState() => _AppNavigationState();
}

class _AppNavigationState extends State<AppNavigation> {
  int _selectedIndex = 0;
  late bool _isOfficerMode;

  /// Initializes the starting mode (Officer Mode for officers/admin, Student otherwise).
  @override
  void initState() {
    super.initState();
    // Default officers and admin to Officer Mode on login.
    _isOfficerMode = widget.user.role.hasOfficerPrivileges;
  }

  /// Drops back to Student Mode if officer privileges are revoked at runtime.
  @override
  void didUpdateWidget(covariant AppNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Force back to Student Mode if officer privileges were revoked.
    if (!widget.user.role.hasOfficerPrivileges && _isOfficerMode) {
      _isOfficerMode = false;
      _selectedIndex = 0;
    }
  }

  /// Switches between Student Mode and Officer Mode and resets to the first tab.
  void _toggleMode() {
    // Guard against non-officers toggling mode.
    if (!widget.user.role.hasOfficerPrivileges) return;
    setState(() {
      _isOfficerMode = !_isOfficerMode;
      _selectedIndex = 0;
    });
  }

  /// Builds the 5-tab Officer/Admin shell or 4-tab Student shell.
  @override
  Widget build(BuildContext context) {
    // Confirm both toggle state and current role allow Officer Mode.
    final activeOfficerMode =
        _isOfficerMode && widget.user.role.hasOfficerPrivileges;

    // Officer & Admin 5-tab navigation (Home, Events, Scan, Records, Profile).
    if (activeOfficerMode) {
      final officerScreens = [
        OfficerHomeScreen(
          user: widget.user,
          onGoToScan: () => setState(() => _selectedIndex = 2),
          onGoToEvents: () => setState(() => _selectedIndex = 1),
        ),
        const ManageEventsScreen(),
        const ScanScreen(),
        const AttendanceRecordsScreen(),
        StudentProfileScreen(
          user: widget.user,
          isOfficerMode: true,
          onToggleMode: _toggleMode,
        ),
      ];

      final safeIndex = _selectedIndex.clamp(0, officerScreens.length - 1);

      return Scaffold(
        body: officerScreens[safeIndex],
        bottomNavigationBar: NavigationBar(
          selectedIndex: safeIndex,
          indicatorColor: AppColors.primary.withValues(alpha: 0.14),
          onDestinationSelected: (i) => setState(() => _selectedIndex = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home, color: AppColors.primary),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_outlined),
              selectedIcon: Icon(Icons.event, color: AppColors.primary),
              label: 'Events',
            ),
            NavigationDestination(
              icon: Icon(Icons.qr_code_scanner_outlined),
              selectedIcon:
                  Icon(Icons.qr_code_scanner, color: AppColors.primary),
              label: 'Scan',
            ),
            NavigationDestination(
              icon: Icon(Icons.list_alt_outlined),
              selectedIcon: Icon(Icons.list_alt, color: AppColors.primary),
              label: 'Records',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: AppColors.primary),
              label: 'Profile',
            ),
          ],
        ),
      );
    }

    final studentScreens = [
      StudentHomeScreen(user: widget.user),
      const EventsScreen(),
      AttendanceHistoryScreen(user: widget.user),
      StudentProfileScreen(
        user: widget.user,
        isOfficerMode: false,
        onToggleMode:
            widget.user.role.hasOfficerPrivileges ? _toggleMode : null,
      ),
    ];

    final safeIndex = _selectedIndex.clamp(0, studentScreens.length - 1);

    return Scaffold(
      body: studentScreens[safeIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        indicatorColor: AppColors.primary.withValues(alpha: 0.14),
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primary),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event, color: AppColors.primary),
            label: 'Events',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history, color: AppColors.primary),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppColors.primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
