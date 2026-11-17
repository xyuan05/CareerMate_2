import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/feedback_widgets.dart';
import '../../core/widgets/page_hero.dart';
import '../../models/history_record.dart';
import '../../providers/app_state.dart';
import '../history/history_screen.dart';

/// Dashboard Interface (Section 4.8.2 a).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final name = app.profile.fullName.trim().split(' ').first;
    final completeness = app.profile.completeness;
    final showCompleteness = app.profileLoaded && completeness < 1;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: app.loadAccount,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              PageHero(
                eyebrow: 'Dashboard',
                title: name.isEmpty ? 'Hello!' : 'Hello, $name!',
                description: 'What would you like to work on today?',
                trailing: _Avatar(
                  initial: name.isEmpty ? null : name[0].toUpperCase(),
                  onTap: () => context.go('/profile'),
                ),
                bottom: showCompleteness
                    ? _ProfileProgress(
                        value: completeness,
                        onTap: () => context.go('/profile'),
                      )
                    : null,
              ),
              const SizedBox(height: 20),
              if (app.accountError != null) ...[
                ErrorPanel(error: app.accountError!, onRetry: app.loadAccount),
                const SizedBox(height: 16),
              ],
              _FeatureCard(
                icon: Icons.description_outlined,
                color: AppColors.resume,
                title: 'Resume Analysis',
                subtitle:
                    'Upload a PDF resume and get a score with improvement tips.',
                onTap: () => context.go('/resume'),
                wide: true,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _FeatureCard(
                      icon: Icons.compare_arrows_rounded,
                      color: AppColors.compatibility,
                      title: 'Resume–Job Compatibility',
                      subtitle: 'Compare your resume with a job description.',
                      onTap: () => context.go('/tools/compatibility'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FeatureCard(
                      icon: Icons.work_outline_rounded,
                      color: AppColors.recommendation,
                      title: 'Job-Role Recommendations',
                      subtitle: 'Discover roles that suit your background.',
                      onTap: () => context.go('/tools/recommend'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _FeatureCard(
                      icon: Icons.mic_none_rounded,
                      color: AppColors.interview,
                      title: 'Mock Interview',
                      subtitle:
                          'Practise answering out loud and receive AI feedback.',
                      onTap: () => context.go('/tools/interview'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FeatureCard(
                      icon: Icons.history_rounded,
                      color: AppColors.history,
                      title: 'Result History',
                      subtitle: 'Review your previous results and progress.',
                      onTap: () => context.go('/history'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SectionHeader(
                title: 'Recent results',
                action: TextButton(
                  onPressed: () => context.go('/history'),
                  child: const Text('See all'),
                ),
              ),
              if (app.historyLoading && !app.historyLoaded)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, type) in const [
                        HistoryType.resumeAnalysis,
                        HistoryType.compatibility,
                        HistoryType.interview,
                      ].indexed) ...[
                        if (i > 0) const Divider(indent: 72),
                        _RecentResult(type: type, record: app.latestOf(type)),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initial, required this.onTap});

  final String? initial;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Profile',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.goldGradient,
          ),
          child: initial == null
              ? const Icon(Icons.person_rounded, color: AppColors.ink)
              : Text(
                  initial!,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(color: AppColors.ink),
                ),
        ),
      ),
    );
  }
}

class _ProfileProgress extends StatelessWidget {
  const _ProfileProgress({required this.value, required this.onTap});

  final double value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final percent = (value * 100).round();
    return Material(
      color: Colors.white.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Complete your profile ($percent%)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'for more relevant recommendations and interview questions.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  color: AppColors.primary,
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.wide = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.titleSmall?.copyWith(height: 1.25)),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
      ],
    );

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: wide
          ? Row(
              children: [
                IconBadge(icon: icon, color: color, size: 52, filled: true),
                const SizedBox(width: 14),
                Expanded(child: text),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.textSecondary,
                ),
              ],
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 150),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconBadge(icon: icon, color: color, size: 44),
                  const SizedBox(height: 14),
                  text,
                ],
              ),
            ),
    );
  }
}

class _RecentResult extends StatelessWidget {
  const _RecentResult({required this.type, required this.record});

  final HistoryType type;
  final HistoryRecord? record;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final secondary = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return InkWell(
      onTap: r == null
          ? null
          : () => context.go('/history/${r.type.key}/${r.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            IconBadge(
              icon: historyIcon(type),
              color: historyColor(type),
              size: 42,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.label, style: secondary),
                  const SizedBox(height: 2),
                  Text(
                    r == null ? 'No result yet' : r.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: r == null
                          ? AppColors.textSecondary
                          : AppColors.text,
                    ),
                  ),
                  if (r != null)
                    Text(formatDateTime(r.createdAt), style: secondary),
                ],
              ),
            ),
            if (r?.score != null) ScorePill(score: r!.score!),
          ],
        ),
      ),
    );
  }
}
