import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Dark gradient banner at the top of a screen: optional eyebrow and title,
/// a short description and an accent icon, with soft decorative glows.
class PageHero extends StatelessWidget {
  const PageHero({
    super.key,
    required this.description,
    this.title,
    this.eyebrow,
    this.icon,
    this.accent = AppColors.primary,
    this.trailing,
    this.bottom,
  });

  final String? eyebrow;
  final String? title;
  final String description;
  final IconData? icon;
  final Color accent;

  /// Replaces the icon at the top right (e.g. an avatar).
  final Widget? trailing;

  /// Extra content under the description (e.g. a progress bar).
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.inkGradient),
        child: Stack(
          children: [
            Positioned(
              top: -50,
              right: -30,
              child: _Glow(size: 160, color: accent, alpha: 0.22),
            ),
            Positioned(
              bottom: -40,
              left: -30,
              child: _Glow(size: 110, color: accent, alpha: 0.10),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (eyebrow != null) ...[
                              Text(
                                eyebrow!.toUpperCase(),
                                style: textTheme.labelSmall?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                            if (title != null) ...[
                              Text(
                                title!,
                                style: textTheme.headlineSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            Text(
                              description,
                              style: textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.72),
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (trailing != null || icon != null) ...[
                        const SizedBox(width: 16),
                        trailing ??
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Icon(icon, color: accent, size: 24),
                            ),
                      ],
                    ],
                  ),
                  if (bottom != null) ...[const SizedBox(height: 18), bottom!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color, required this.alpha});

  final double size;
  final Color color;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

/// Large screen title used on the top-level tabs, which have no app bar.
class TabTitle extends StatelessWidget {
  const TabTitle({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(letterSpacing: -0.5),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
