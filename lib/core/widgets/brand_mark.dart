import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The CareerMate logo tile used on the splash, sign-in screens and loading overlay.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64, this.inverted = false});

  final double size;

  /// Dark tile with a yellow icon instead of a yellow tile with a dark icon.
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: inverted ? AppColors.ink : null,
        gradient: inverted ? null : AppColors.goldGradient,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: inverted
            ? null
            : [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.30),
                  blurRadius: size * 0.4,
                  offset: Offset(0, size * 0.12),
                ),
              ],
      ),
      child: Icon(
        Icons.work_outline_rounded,
        color: inverted ? AppColors.primary : AppColors.ink,
        size: size * 0.5,
      ),
    );
  }
}
