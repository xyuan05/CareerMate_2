import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/feedback_widgets.dart';
import '../../core/widgets/loading_overlay.dart';
import '../../models/compatibility_result.dart';
import '../../models/history_record.dart';
import '../../models/interview_models.dart';
import '../../models/job_recommendation.dart';
import '../../models/resume_analysis.dart';
import '../../providers/app_state.dart';
import '../../services/careermate_service.dart';
import '../compatibility/compatibility_screen.dart';
import '../interview/interview_screen.dart';
import '../recommend/role_details_screen.dart';
import '../resume/resume_screen.dart';

/// Result Details Interface (Section 4.8.7 b). Uses the same layout as the original
/// result screen for each result type.
class HistoryDetailScreen extends StatefulWidget {
  const HistoryDetailScreen({super.key, required this.type, required this.id});

  final HistoryType type;
  final String id;

  @override
  State<HistoryDetailScreen> createState() => _HistoryDetailScreenState();
}

class _HistoryDetailScreenState extends State<HistoryDetailScreen>
    with BusyStateMixin {
  Map<String, dynamic>? _data;
  AppException? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _data = null;
    });
    try {
      final data = await context.read<CareerMateService>().getHistoryRecord(
        widget.type,
        widget.id,
      );
      if (mounted) setState(() => _data = data);
    } catch (e) {
      if (mounted) setState(() => _error = AppException.from(e));
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Delete result?',
      message:
          'This ${widget.type.label.toLowerCase()} result will be permanently deleted.',
    );
    if (!ok || !mounted) return;
    final app = context.read<AppState>();
    final done = await runBusy('Deleting…', () async {
      await app.deleteHistoryRecord(widget.type, widget.id);
      return true;
    });
    if (done == true && mounted) {
      showSuccess(context, 'Result deleted');
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      visible: busy,
      message: busyMessage,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.type.label),
          actions: [
            IconButton(
              tooltip: 'Delete result',
              onPressed: _data == null || busy ? null : _delete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
            ),
          ],
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [ErrorPanel(error: _error!, onRetry: _load)],
      );
    }
    final data = _data;
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }

    switch (widget.type) {
      case HistoryType.resumeAnalysis:
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ResumeAnalysisView(analysis: ResumeAnalysis.fromJson(data)),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/resume'),
              child: const Text('Analyse Again'),
            ),
          ],
        );
      case HistoryType.compatibility:
        final result = CompatibilityResult.fromJson(data);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            CompatibilityResultView(result: result),
            const SizedBox(height: 12),
            AppCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                leading: const Icon(Icons.article_outlined),
                title: const Text(
                  'Job description',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.jobDescription,
                    style: const TextStyle(height: 1.45),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/tools/compatibility'),
              child: const Text('Assess Again'),
            ),
          ],
        );
      case HistoryType.recommendation:
        final rec = JobRecommendation.fromJson(data);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                'Recommended on ${formatDateTime(rec.createdAt)}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            ),
            Expanded(child: RecommendationDetailsView(recommendation: rec)),
          ],
        );
      case HistoryType.interview:
        final detail = InterviewSessionDetail.fromJson(data);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            InterviewResultView(detail: detail),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => context.go(
                Uri(
                  path: '/tools/interview',
                  queryParameters: {'role': detail.session.jobRole},
                ).toString(),
              ),
              child: const Text('Practise Again'),
            ),
          ],
        );
    }
  }
}
