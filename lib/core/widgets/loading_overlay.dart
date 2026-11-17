import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'brand_mark.dart';

/// Blocks the screen while a request is running and shows what is happening.
class LoadingOverlay extends StatelessWidget {
  const LoadingOverlay({
    super.key,
    required this.visible,
    required this.child,
    this.message,
  });

  final bool visible;
  final Widget child;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (visible) Positioned.fill(child: _OverlayBody(message: message)),
      ],
    );
  }
}

class _OverlayBody extends StatelessWidget {
  const _OverlayBody({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    // Fades in by animating the blur and tint directly: an Opacity layer around a
    // BackdropFilter stops it from drawing on some platforms (Flutter web).
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      builder: (context, t, card) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 4 * t + 0.01, sigmaY: 4 * t + 0.01),
        child: ColoredBox(
          color: AppColors.ink.withValues(alpha: 0.5 * t),
          child: Center(
            child: Transform.scale(scale: 0.94 + 0.06 * t, child: card),
          ),
        ),
      ),
      child: _card(context),
    );
  }

  Widget _card(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: 240,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BrandSpinner(),
          const SizedBox(height: 20),
          Text(
            message ?? 'Please wait…',
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'This may take a few seconds',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// The logo inside a spinning yellow ring.
class BrandSpinner extends StatelessWidget {
  const BrandSpinner({super.key, this.size = 72, this.trackColor});

  final double size;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              strokeWidth: 4,
              strokeCap: StrokeCap.round,
              color: AppColors.primary,
              backgroundColor:
                  trackColor ?? AppColors.primary.withValues(alpha: 0.18),
            ),
          ),
          BrandMark(size: size * 0.58, inverted: true),
        ],
      ),
    );
  }
}
