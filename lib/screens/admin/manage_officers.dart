import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/officer_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/error_widget.dart';
import '../../widgets/loading_widget.dart';

/// Admin-only screen to view active officers and revoke officer access.
class ManageOfficersScreen extends StatefulWidget {
  const ManageOfficersScreen({super.key});

  @override
  State<ManageOfficersScreen> createState() => _ManageOfficersScreenState();
}

class _ManageOfficersScreenState extends State<ManageOfficersScreen> {
  final _officerService = OfficerService();

  /// Confirms and revokes an officer's access via RPC, reverting them to student.
  Future<void> _confirmRevoke(AppUser officer) async {
    // Ask admin to confirm revoking this officer's permissions.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revoke Officer Access'),
        content: Text(
          'Revoke officer permissions for ${officer.fullName} (${officer.studentId})? They will return to student-only access.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );

    // Call RPC to downgrade role if confirmed.
    if (confirmed == true) {
      await _officerService.revokeOfficerAccess(officer.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Revoked officer access for ${officer.fullName}.')),
        );
      }
    }
  }

  /// Builds the realtime list of active officers with a Revoke action.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Manage Officers'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<AppUser>>(
        stream: _officerService.watchOfficers(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingWidget(message: 'Loading officers...');
          }
          if (snapshot.hasError) {
            return const AppErrorWidget(message: 'Failed to load officers.');
          }

          final officers = snapshot.data ?? [];
          if (officers.isEmpty) {
            return const Center(
              child: Text(
                'No active officers yet.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: officers.length,
            itemBuilder: (context, index) {
              final officer = officers[index];
              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFDBEAFE),
                    child: Icon(Icons.shield_outlined, color: AppColors.primary),
                  ),
                  title: Text(
                    officer.fullName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${officer.studentId} • ${officer.course}'),
                  trailing: TextButton(
                    onPressed: () => _confirmRevoke(officer),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    child: const Text('Revoke'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
