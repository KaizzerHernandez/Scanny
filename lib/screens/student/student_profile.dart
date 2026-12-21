import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/officer_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/validators.dart';
import '../admin/manage_officers.dart';
import '../admin/officer_requests.dart';

/// Profile screen with edit, officer request, mode switch, and admin links.
class StudentProfileScreen extends StatefulWidget {
  final AppUser user;
  final bool isOfficerMode;
  final VoidCallback? onToggleMode;

  const StudentProfileScreen({
    super.key,
    required this.user,
    required this.isOfficerMode,
    this.onToggleMode,
  });

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  final _authService = AuthService();
  final _officerService = OfficerService();

  /// Opens a dialog to update the student's name, course, and year level.
  Future<void> _showEditProfileDialog() async {
    // Pre-fill controllers with the current user's profile values.
    final nameCtrl = TextEditingController(text: widget.user.fullName);
    final courseCtrl = TextEditingController(text: widget.user.course);
    String yearLevel = widget.user.yearLevel.isNotEmpty
        ? widget.user.yearLevel
        : '1st Year';
    final formKey = GlobalKey<FormState>();

    // Show modal form dialog and persist changes on Save.
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Profile'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (v) => Validators.validateRequired(v, 'Full name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: courseCtrl,
                  decoration: const InputDecoration(labelText: 'Course / Program'),
                  validator: (v) =>
                      Validators.validateRequired(v, 'Course/program'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: yearLevel,
                  decoration: const InputDecoration(labelText: 'Year Level'),
                  items: const ['1st Year', '2nd Year', '3rd Year', '4th Year']
                      .map((y) => DropdownMenuItem(value: y, child: Text(y)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => yearLevel = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                await _authService.updateProfile(
                  fullName: nameCtrl.text,
                  course: courseCtrl.text,
                  yearLevel: yearLevel,
                );
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
      );
    }
  }

  /// Opens a dialog for a student to apply for officer permissions.
  Future<void> _showOfficerRequestDialog() async {
    // Prepare form controllers for requested position and reason.
    final positionCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    // Show modal dialog and submit the pending request to Supabase.
    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request Officer Access'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: positionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Organization Position',
                  hintText: 'e.g. Secretary, PIO, Auditor',
                ),
                validator: (v) =>
                    Validators.validateRequired(v, 'Position'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  hintText: 'Why do you need officer access?',
                ),
                validator: (v) => Validators.validateRequired(v, 'Reason'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await _officerService.submitRequest(
                requestedPosition: positionCtrl.text,
                reason: reasonCtrl.text,
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );

    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Officer access request submitted.')),
      );
    }
  }

  /// Builds the profile card, mode switch, admin links, officer request card, and logout.
  @override
  Widget build(BuildContext context) {
    final user = widget.user;

    // Render profile details and role-specific action sections.
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.isOfficerMode ? 'Officer Profile' : 'Profile'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Profile',
            onPressed: _showEditProfileDialog,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: const Icon(
                      Icons.person,
                      size: 38,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    user.fullName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Chip(
                    label: Text(user.role.label),
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    labelStyle: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Divider(height: 28),
                  _InfoRow(label: 'Student ID', value: user.studentId),
                  _InfoRow(label: 'Course / Program', value: user.course),
                  _InfoRow(label: 'Year Level', value: user.yearLevel),
                  _InfoRow(label: 'Email', value: user.email),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (user.role.hasOfficerPrivileges && widget.onToggleMode != null) ...[
            FilledButton.icon(
              onPressed: widget.onToggleMode,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: Icon(
                widget.isOfficerMode
                    ? Icons.school_outlined
                    : Icons.admin_panel_settings_outlined,
              ),
              label: Text(
                widget.isOfficerMode
                    ? 'Switch to Student Mode'
                    : 'Switch to Officer Mode',
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (user.role == UserRole.admin) ...[
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.pending_actions_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Officer Access Requests'),
                    subtitle: const Text('Approve or reject student requests'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const OfficerRequestsScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.manage_accounts_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Manage Officers'),
                    subtitle: const Text('View or revoke officer access'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ManageOfficersScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (user.role == UserRole.student) ...[
            StreamBuilder<List<OfficerRequest>>(
              stream: _officerService.watchMyRequests(user.id),
              builder: (context, snapshot) {
                final requests = snapshot.data ?? [];
                final latest = requests.isNotEmpty ? requests.first : null;
                final hasPending = latest?.status == 'pending';

                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Officer Access',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (latest != null) ...[
                          Text(
                            'Latest Request (${latest.requestedPosition}): ${latest.status.toUpperCase()}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: switch (latest.status) {
                                'approved' => AppColors.success,
                                'rejected' || 'revoked' => AppColors.error,
                                _ => AppColors.warning,
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                        ] else
                          const Text(
                            'Hold an iBITS ORG position? Request officer access.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed:
                              hasPending ? null : _showOfficerRequestDialog,
                          icon: const Icon(Icons.assignment_ind_outlined),
                          label: Text(
                            hasPending
                                ? 'Request Pending Approval'
                                : 'Request Officer Access',
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: () => _authService.logout(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Log Out'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  /// Builds a label-value row for profile details.
  @override
  Widget build(BuildContext context) {
    // Display fixed-width label beside expanded value text.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
