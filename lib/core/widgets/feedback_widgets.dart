import 'package:flutter/material.dart';

import '../errors/app_exception.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'app_photo.dart';

/// Confirmation before irreversible actions such as deletion (Section 4.8.7).
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: destructive ? AppColors.danger : AppColors.text,
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showSuccess(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.success,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

/// Shows an error and, when the operation can be repeated, a Retry action (NFR11).
void showError(BuildContext context, Object error, {VoidCallback? onRetry}) {
  final e = AppException.from(error);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_rounded, color: Color(0xFFFF8A8E), size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(e.message)),
          ],
        ),
        duration: const Duration(seconds: 6),
        action: e.retryable && onRetry != null
            ? SnackBarAction(
                label: 'Retry',
                textColor: AppColors.primary,
                onPressed: onRetry,
              )
            : null,
      ),
    );
}

/// Empty state with an optional call to action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          // Calm desk photo with the section's icon on a small badge.
          SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ClipOval(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border, width: 4),
                    ),
                    child: const AppPhoto(AppImages.empty),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 4,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.background, width: 3),
                    ),
                    child: Icon(icon, size: 20, color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Inline error panel with a Retry button, for screens whose data failed to load.
class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.error, required this.onRetry});

  final AppException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.cloud_off_rounded,
                color: AppColors.danger,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(error.message)),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

/// Runs an async operation with a loading overlay and consistent error handling.
/// Screens call [runBusy] and render `LoadingOverlay(visible: busy, ...)`.
mixin BusyStateMixin<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? busyMessage;

  Future<R?> runBusy<R>(
    String message,
    Future<R> Function() action, {
    String? successMessage,
    bool retryable = true,
  }) async {
    if (busy) return null;
    setState(() {
      busy = true;
      busyMessage = message;
    });
    try {
      final result = await action();
      if (mounted && successMessage != null) {
        showSuccess(context, successMessage);
      }
      return result;
    } catch (e) {
      if (mounted) {
        showError(
          context,
          e,
          onRetry: retryable
              ? () => runBusy(
                  message,
                  action,
                  successMessage: successMessage,
                  retryable: retryable,
                )
              : null,
        );
      }
      return null;
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          busyMessage = null;
        });
      }
    }
  }
}
