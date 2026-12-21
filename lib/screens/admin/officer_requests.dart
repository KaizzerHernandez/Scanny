import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/user_model.dart';
import '../../services/officer_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/error_widget.dart';
import '../../widgets/loading_widget.dart';

/// Admin-only screen to approve or reject student officer requests.
class OfficerRequestsScreen extends StatefulWidget {
  const OfficerRequestsScreen({super.key});

  @override
  State<OfficerRequestsScreen> createState() => _OfficerRequestsScreenState();
}

class _OfficerRequestsScreenState extends State<OfficerRequestsScreen> {
  final _officerService = OfficerService();
  String? _processingId;

  /// Sends the admin's approve/reject decision to Supabase and shows feedback.
  Future<void> _review(OfficerRequest req, String decision) async {
    // Mark this request as processing to disable its buttons.
    setState(() => _processingId = req.id);
    try {
      // Call admin RPC to update request status and promote user if approved.
      await _officerService.reviewRequest(
        requestId: req.id,
        decision: decision,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Request ${decision == 'approved' ? 'approved' : 'rejected'}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  /// Builds the realtime list of student officer access requests.
  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('MMM d, yyyy • h:mm a');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Officer Access Requests'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<OfficerRequest>>(
        stream: _officerService.watchAllRequests(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingWidget(message: 'Loading requests...');
          }
          if (snapshot.hasError) {
            return const AppErrorWidget(
              message: 'Failed to load officer requests.',
            );
          }

          final requests = snapshot.data ?? [];
          if (requests.isEmpty) {
            return const Center(
              child: Text(
                'No officer access requests yet.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final req = requests[index];
              final isPending = req.status == 'pending';
              final isBusy = _processingId == req.id;

              final statusColor = switch (req.status) {
                'approved' => AppColors.success,
                'rejected' || 'revoked' => AppColors.error,
                _ => AppColors.warning,
              };

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              req.studentName ?? 'Student',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              req.status.toUpperCase(),
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (req.studentId != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${req.studentId} • ${req.course ?? ''} ${req.yearLevel ?? ''}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        'Position: ${req.requestedPosition}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        req.reason,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Submitted ${fmt.format(req.createdAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (isPending) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isBusy
                                    ? null
                                    : () => _review(req, 'rejected'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  side: const BorderSide(
                                    color: AppColors.error,
                                  ),
                                ),
                                child: const Text('Reject'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: isBusy
                                    ? null
                                    : () => _review(req, 'approved'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.success,
                                ),
                                child: const Text('Approve'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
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
