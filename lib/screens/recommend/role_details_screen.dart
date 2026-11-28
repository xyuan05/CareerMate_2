import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_photo.dart';
import '../../core/widgets/immersive_page.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/result_sections.dart';
import '../../models/job_recommendation.dart';
import 'recommend_screen.dart';

/// Arguments for the Job-Role Details Interface.
class RoleDetailsArgs {
  const RoleDetailsArgs({required this.recommendation, required this.label});

  final JobRecommendation recommendation;
  final String label;
}

/// Job-Role Details Interface (Section 4.8.5 b).
class RoleDetailsScreen extends StatelessWidget {
  const RoleDetailsScreen({super.key, required this.args});

  final RoleDetailsArgs args;

  @override
  Widget build(BuildContext context) {
    return ImmersivePage(
      image: AppImages.recommendation,
      eyebrow: 'Role details',
      title: args.recommendation.jobRole,
      children: [
        RecommendationDetailsView(
          recommendation: args.recommendation,
          label: args.label,
        ),
      ],
    );
  }
}

/// Shared by the details screen and Result History.
class RecommendationDetailsView extends StatelessWidget {
  const RecommendationDetailsView({
    super.key,
    required this.recommendation,
    this.label,
  });

  final JobRecommendation recommendation;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final r = recommendation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Row(
            children: [
              const IconBadge(
                icon: Icons.work_outline_rounded,
                color: AppColors.recommendation,
                size: 52,
                filled: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.jobRole,
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(letterSpacing: -0.3),
                    ),
                    const SizedBox(height: 8),
                    MatchBadge(
                      label:
                          label ?? matchLabel(r.matchScore, isTopResult: false),
                      score: r.matchScore,
                      highlighted: label == 'Best Match',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...spaced([
          BulletSection(
            title: 'Why this role suits you',
            items: [r.reason],
            tone: ResultTone.positive,
          ),
          TagSection(
            title: 'Matching skills',
            items: r.matchingSkills,
            tone: ResultTone.positive,
          ),
          BulletSection(
            title: 'Areas to improve',
            items: r.improvementAreas,
            tone: ResultTone.negative,
          ),
          BulletSection(
            title: 'Suggested next steps',
            items: r.nextSteps,
            tone: ResultTone.info,
          ),
          ElevatedButton.icon(
            onPressed: () => context.go(
              Uri(
                path: '/tools/interview',
                queryParameters: {'role': r.jobRole},
              ).toString(),
            ),
            icon: const Icon(Icons.mic_none_rounded),
            label: const Text('Practise Interview for This Role'),
          ),
          const AiDisclaimerBanner(),
        ]),
      ],
    );
  }
}
