import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Round profile photo. Shows the user's initial on a gold circle when there is no
/// photo, while it loads, or if it fails to load.
class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({
    super.key,
    required this.url,
    required this.name,
    this.size = 48,
    this.borderColor = Colors.white,
  });

  final String? url;
  final String name;
  final double size;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? null : name.trim()[0].toUpperCase();
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.goldGradient),
      child: Center(
        child: initial == null
            ? Icon(Icons.person_rounded, color: AppColors.ink, size: size * 0.5)
            : Text(
                initial,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.ink,
                  fontSize: size * 0.4,
                ),
              ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: size >= 72 ? 3 : 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.30),
            blurRadius: size * 0.25,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: ClipOval(
        child: url == null
            ? fallback
            : Image.network(
                url!,
                fit: BoxFit.cover,
                semanticLabel: 'Profile photo',
                gaplessPlayback: true,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : fallback,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
