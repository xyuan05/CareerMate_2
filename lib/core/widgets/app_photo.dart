import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Photos bundled in assets/images/.
class AppImages {
  static const login = 'assets/images/login.jpg';
  static const dashboard = 'assets/images/dashboard.jpg';
  static const resume = 'assets/images/resume.jpg';
  static const compatibility = 'assets/images/compatibility.jpg';
  static const recommendation = 'assets/images/recommendation.jpg';
  static const interview = 'assets/images/interview.jpg';
  static const history = 'assets/images/history.jpg';
  static const profile = 'assets/images/profile.jpg';
  static const empty = 'assets/images/empty.jpg';
}

/// An asset photo that fills its box and fades in once decoded. Falls back to a
/// plain ink background if the file cannot be loaded.
class AppPhoto extends StatelessWidget {
  const AppPhoto(
    this.asset, {
    super.key,
    this.alignment = Alignment.center,
    this.fit = BoxFit.cover,
  });

  final String asset;
  final Alignment alignment;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      fit: fit,
      alignment: alignment,
      width: double.infinity,
      height: double.infinity,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          child: child,
        );
      },
      errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.inkSoft),
    );
  }
}

/// Photo with a dark gradient on top so white text over it stays readable.
class ShadedPhoto extends StatelessWidget {
  const ShadedPhoto(
    this.asset, {
    super.key,
    this.alignment = Alignment.center,
    this.strength = 1,
    this.fromBottom = false,
  });

  final String asset;
  final Alignment alignment;

  /// 0 - 1: how dark the overlay is.
  final double strength;

  /// Darken from the bottom (for captions) instead of from the left (for banners).
  final bool fromBottom;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink;
    return Stack(
      fit: StackFit.expand,
      children: [
        AppPhoto(asset, alignment: alignment),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: fromBottom ? Alignment.bottomCenter : Alignment.centerLeft,
              end: fromBottom ? Alignment.topCenter : Alignment.centerRight,
              colors: [
                ink.withValues(alpha: 0.92 * strength),
                ink.withValues(alpha: 0.70 * strength),
                ink.withValues(alpha: (fromBottom ? 0.05 : 0.30) * strength),
              ],
              stops: const [0, 0.45, 1],
            ),
          ),
        ),
      ],
    );
  }
}
