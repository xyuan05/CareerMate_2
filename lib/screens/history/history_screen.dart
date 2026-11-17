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

/// Result History Interface (Section 4.8.7 a, FR23).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryType? _filter;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final records = _filter == null
        ? app.history
        : app.history.where((h) => h.type == _filter).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: app.refreshHistory,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const TabTitle(title: 'Result History'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      selected: _filter == null,
                      onTap: () => setState(() => _filter = null),
                    ),
                    for (final type in HistoryType.values)
                      _FilterChip(
                        label: type.label,
                        selected: _filter == type,
                        onTap: () => setState(() => _filter = type),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (app.historyError != null) ...[
                ErrorPanel(
                  error: app.historyError!,
                  onRetry: app.refreshHistory,
                ),
                const SizedBox(height: 16),
              ],
              if (app.historyLoading && !app.historyLoaded)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (records.isEmpty && app.historyError == null)
                EmptyState(
                  icon: Icons.history_rounded,
                  message: _filter == null
                      ? 'You have not completed any analysis or interview yet.'
                      : 'No ${_filter!.label.toLowerCase()} results yet.',
                  actionLabel: 'Start a Resume Analysis',
                  onAction: () => context.go('/resume'),
                )
              else
                ...records.map((r) => _HistoryCard(record: r)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: AppColors.ink,
        backgroundColor: AppColors.surface,
        side: BorderSide(color: selected ? AppColors.ink : AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        labelStyle: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : AppColors.text,
        ),
      ),
    );
  }
}

IconData historyIcon(HistoryType type) => switch (type) {
  HistoryType.resumeAnalysis => Icons.description_outlined,
  HistoryType.compatibility => Icons.compare_arrows_rounded,
  HistoryType.recommendation => Icons.work_outline_rounded,
  HistoryType.interview => Icons.mic_none_rounded,
};

Color historyColor(HistoryType type) => switch (type) {
  HistoryType.resumeAnalysis => AppColors.resume,
  HistoryType.compatibility => AppColors.compatibility,
  HistoryType.recommendation => AppColors.recommendation,
  HistoryType.interview => AppColors.interview,
};

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.record});

  final HistoryRecord record;

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'Delete result?',
      message:
          'This ${record.type.label.toLowerCase()} result will be permanently deleted.',
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<AppState>().deleteHistoryRecord(
        record.type,
        record.id,
      );
      if (context.mounted) showSuccess(context, 'Result deleted');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => context.push('/history/${record.type.key}/${record.id}'),
        child: Row(
          children: [
            IconBadge(
              icon: historyIcon(record.type),
              color: historyColor(record.type),
              size: 46,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.type.label.toUpperCase(),
                    style: secondary?.copyWith(
                      color: historyColor(record.type),
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    record.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (record.subtitle.isNotEmpty)
                    Text(
                      record.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: secondary,
                    ),
                  Text(formatDateTime(record.createdAt), style: secondary),
                ],
              ),
            ),
            if (record.score != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ScorePill(score: record.score!),
              ),
            IconButton(
              tooltip: 'Delete result',
              onPressed: () => _delete(context),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
