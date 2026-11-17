import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/page_hero.dart';

class ToolsHubScreen extends StatelessWidget {
  const ToolsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const TabTitle(title: 'AI Tools'),
            const PageHero(
              title: 'Choose a career tool',
              description:
                  'Check your fit for a job, discover suitable roles and '
                  'practise for interviews.',
              icon: Icons.auto_awesome,
            ),
            const SizedBox(height: 20),
            _ToolTile(
              icon: Icons.compare_arrows_rounded,
              color: AppColors.compatibility,
              title: 'Resume–Job Compatibility',
              subtitle: 'Match your resume against a job description',
              onTap: () => context.push('/tools/compatibility'),
            ),
            const SizedBox(height: 12),
            _ToolTile(
              icon: Icons.recommend_rounded,
              color: AppColors.recommendation,
              title: 'Job-Role Recommendations',
              subtitle: 'Discover roles that fit your profile',
              onTap: () => context.push('/tools/recommend'),
            ),
            const SizedBox(height: 12),
            _ToolTile(
              icon: Icons.mic_rounded,
              color: AppColors.interview,
              title: 'Mock Interview',
              subtitle: 'Practise spoken answers and get AI feedback',
              onTap: () => context.push('/tools/interview'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          IconBadge(icon: icon, color: color, size: 56, filled: true),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(Icons.arrow_forward_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
