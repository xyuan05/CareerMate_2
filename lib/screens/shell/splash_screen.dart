import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_photo.dart';
import '../../core/widgets/brand_mark.dart';

/// Shown while Supabase restores the saved login.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.inkGradient),
        child: Stack(
          children: [
            const Positioned.fill(
              child: ShadedPhoto(
                AppImages.login,
                alignment: Alignment(0, -0.4),
                fromBottom: true,
                strength: 1,
              ),
            ),
            // Extra darkening in the middle so the logo and name stand out.
            Positioned.fill(
              child: ColoredBox(color: AppColors.ink.withValues(alpha: 0.35)),
            ),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  const BrandMark(size: 96),
                  const SizedBox(height: 28),
                  Text(
                    AppConstants.appName,
                    style: textTheme.headlineLarge?.copyWith(
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'AI career preparation for fresh graduates',
                    style: textTheme.bodyLarge?.copyWith(color: Colors.white70),
                  ),
                  const Spacer(flex: 3),
                  SizedBox(
                    width: 140,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        color: AppColors.primary,
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Getting things ready…',
                    style: textTheme.bodySmall?.copyWith(color: Colors.white54),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
