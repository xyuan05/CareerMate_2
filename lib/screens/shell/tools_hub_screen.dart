import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/immersive_page.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_photo.dart';

class ToolsHubScreen extends StatelessWidget {
  const ToolsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ImmersivePage(
      image: AppImages.dashboard,
      imageAlignment: const Alignment(0.6, -0.2),
      eyebrow: 'Choose a career tool',
      title: 'AI Tools',
      description:
          'Check your fit for a job, discover suitable roles and practise for interviews.',
      children: [
        _ToolTile(
          icon: Icons.compare_arrows_rounded,
          color: AppColors.compatibility,
          image: AppImages.compatibility,
          title: 'Resume–Job Compatibility',
          subtitle: 'Match your resume against a job description',
          onTap: () => context.push('/tools/compatibility'),
        ),
        const SizedBox(height: 14),
        _ToolTile(
          icon: Icons.recommend_rounded,
          color: AppColors.recommendation,
          image: AppImages.recommendation,
          title: 'Job-Role Recommendations',
          subtitle: 'Discover roles that fit your profile',
          onTap: () => context.push('/tools/recommend'),
        ),
        const SizedBox(height: 14),
        _ToolTile(
          icon: Icons.mic_rounded,
          color: AppColors.interview,
          image: AppImages.interview,
          title: 'Mock Interview',
          subtitle: 'Practise spoken answers and get AI feedback',
          onTap: () => context.push('/tools/interview'),
        ),
      ],
    );
  }
}

/// Full-width photo card with the tool's name over a darkened photo.
class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.color,
    required this.image,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String image;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      borderColor: Colors.transparent,
      child: SizedBox(
        height: 168,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ShadedPhoto(image, fromBottom: true),
            Positioned(
              left: 16,
              top: 16,
              child: IconBadge(
                icon: icon,
                color: color,
                size: 44,
                filled: true,
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 20,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
