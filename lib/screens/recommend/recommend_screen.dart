import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/feedback_widgets.dart';
import '../../core/widgets/loading_overlay.dart';
import '../../core/widgets/page_hero.dart';
import '../../models/job_recommendation.dart';
import '../../providers/app_state.dart';
import 'role_details_screen.dart';

/// Job-Role Recommendation Interface (Section 4.8.5 a, FR16).
class RecommendScreen extends StatefulWidget {
  const RecommendScreen({super.key});

  @override
  State<RecommendScreen> createState() => _RecommendScreenState();
}

class _RecommendScreenState extends State<RecommendScreen> with BusyStateMixin {
  Future<void> _generate() async {
    final app = context.read<AppState>();
    // Section 4.9.3: ask for more information before calling the AI Service.
    if (!app.profile.isSufficientForRecommendations && app.resumes.isEmpty) {
      await _showInsufficientInfo();
      return;
    }
    setState(() {
      busy = true;
      busyMessage = 'Finding job roles that suit your background…';
    });
    try {
      await app.generateRecommendations();
      if (mounted) showSuccess(context, 'Recommendations generated and saved');
    } on AppException catch (e) {
      if (!mounted) return;
      if (e.reason == 'insufficient-profile') {
        await _showInsufficientInfo();
      } else {
        showError(context, e, onRetry: _generate);
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          busyMessage = null;
        });
      }
    }
  }

  Future<void> _showInsufficientInfo() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('More information needed'),
        content: const Text(
          'To recommend suitable job roles, please add your skills and education or '
          'experience to your profile, or upload your resume.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('/resume'),
            child: const Text('Upload Resume'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('/profile'),
            child: const Text('Complete Profile'),
          ),
        ],
      ),
    );
    if (choice != null && mounted) context.go(choice);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final recs = app.latestRecommendations;

    return LoadingOverlay(
      visible: busy,
      message: busyMessage,
      child: Scaffold(
        appBar: AppBar(title: const Text('Job-Role Recommendations')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const PageHero(
              description:
                  'CareerMate recommends roles based on your education, skills, experience, '
                  'career interests, preferred roles and latest resume.',
              icon: Icons.work_outline_rounded,
              accent: Color(0xFFFFB86B),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : _generate,
              icon: const Icon(Icons.auto_awesome),
              label: Text(
                recs == null
                    ? 'Get Recommendations'
                    : 'Refresh Recommendations',
              ),
            ),
            const SizedBox(height: 20),
            if (recs == null)
              const EmptyState(
                icon: Icons.work_outline_rounded,
                message:
                    'Tap "Get Recommendations" to see job roles that match your background.',
              )
            else if (recs.isEmpty)
              const EmptyState(
                icon: Icons.work_outline_rounded,
                message: 'No recommendations to show.',
              )
            else ...[
              for (var i = 0; i < recs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: RecommendationCard(
                    recommendation: recs[i],
                    label: matchLabel(recs[i].matchScore, isTopResult: i == 0),
                    highlighted: i == 0,
                  ),
                ),
              const AiDisclaimerBanner(),
            ],
          ],
        ),
      ),
    );
  }
}

class RecommendationCard extends StatelessWidget {
  const RecommendationCard({
    super.key,
    required this.recommendation,
    required this.label,
    required this.highlighted,
  });

  final JobRecommendation recommendation;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final r = recommendation;
    return AppCard(
      borderColor: highlighted ? AppColors.primary : null,
      borderWidth: 2,
      onTap: () => context.push(
        '/tools/recommend/details',
        extra: RoleDetailsArgs(recommendation: r, label: label),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.work_outline_rounded,
                color: AppColors.recommendation,
                size: 42,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  r.jobRole,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              MatchBadge(
                label: label,
                score: r.matchScore,
                highlighted: highlighted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            r.reason,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          if (r.matchingSkills.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: r.matchingSkills
                  .take(4)
                  .map(
                    (s) => Chip(
                      label: Text(s),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AppColors.success.withValues(alpha: 0.1),
                      labelStyle: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (r.improvementAreas.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.trending_up_rounded,
                  size: 16,
                  color: AppColors.danger,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'To improve: ${r.improvementAreas.take(3).join(', ')}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: AppColors.danger),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => context.push(
                '/tools/recommend/details',
                extra: RoleDetailsArgs(recommendation: r, label: label),
              ),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('View Details'),
            ),
          ),
        ],
      ),
    );
  }
}

class MatchBadge extends StatelessWidget {
  const MatchBadge({
    super.key,
    required this.label,
    required this.score,
    required this.highlighted,
  });

  final String label;
  final double score;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: highlighted ? AppColors.goldGradient : null,
        color: highlighted ? null : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: highlighted ? null : Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (highlighted) ...[
            const Icon(Icons.star_rounded, size: 14, color: AppColors.ink),
            const SizedBox(width: 4),
          ],
          Text(
            '$label · ${score.round()}%',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
