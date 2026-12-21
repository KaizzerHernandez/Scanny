import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

/// Centered loading spinner with an optional status message.
class LoadingWidget extends StatelessWidget {
  final String? message;

  const LoadingWidget({super.key, this.message});

  /// Builds the centered spinner and optional text label.
  @override
  Widget build(BuildContext context) {
    // Center the progress indicator vertically and horizontally.
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            // Show message below spinner only when provided.
            if (message != null) ...[
              const SizedBox(height: 16),
              Text(
                message!,
                style: const TextStyle(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
