import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/ai_disclaimer.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/feedback_widgets.dart';
import '../../core/widgets/loading_overlay.dart';
import '../../core/widgets/page_hero.dart';
import '../../core/widgets/result_sections.dart';
import '../../core/widgets/score_ring.dart';
import '../../models/interview_models.dart';
import '../../providers/app_state.dart';
import '../../services/careermate_service.dart';
import '../../services/speech_to_text_service.dart';

enum _Stage { setup, question, feedback, result }

enum _RecordState { idle, recording, transcribing }

/// Mock Interview Interfaces (Section 4.8.6) following the Mock Interview Algorithm
/// (Section 4.9.4): FR17 - FR22.
class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key, this.initialRole});

  /// Pre-selected role, e.g. from "Practise Interview for This Role".
  final String? initialRole;

  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> with BusyStateMixin {
  static const _otherRole = '__other__';

  late final CareerMateService _backend;
  late final SpeechToTextService _stt;

  final _setupFormKey = GlobalKey<FormState>();
  final _customRole = TextEditingController();
  final _transcript = TextEditingController();
  String _roleChoice = AppConstants.defaultJobRoles.first;

  _Stage _stage = _Stage.setup;
  InterviewSession? _session;
  List<InterviewQuestion> _questions = [];
  int _index = 0;
  final Map<String, InterviewFeedback> _feedback = {};
  final Map<String, InterviewAnswer> _answers = {};

  _RecordState _recordState = _RecordState.idle;
  Duration _elapsed = Duration.zero;
  Timer? _timer;
  bool _micDenied = false;
  bool _hasTranscript = false;

  @override
  void initState() {
    super.initState();
    _backend = context.read<CareerMateService>();
    _stt = SpeechToTextService(_backend);
    _applyInitialRole(widget.initialRole);
  }

  @override
  void didUpdateWidget(InterviewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialRole != oldWidget.initialRole && _stage == _Stage.setup) {
      setState(() => _applyInitialRole(widget.initialRole));
    }
  }

  void _applyInitialRole(String? role) {
    if (role == null || role.trim().isEmpty) return;
    if (AppConstants.defaultJobRoles.contains(role)) {
      _roleChoice = role;
    } else {
      _roleChoice = _otherRole;
      _customRole.text = role;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_stt.cancel().whenComplete(_stt.dispose));
    final session = _session;
    if (session != null && _stage != _Stage.result && _stage != _Stage.setup) {
      unawaited(_backend.cancelInterview(session.sessionId).catchError((_) {}));
    }
    _customRole.dispose();
    _transcript.dispose();
    super.dispose();
  }

  String get _role =>
      _roleChoice == _otherRole ? _customRole.text.trim() : _roleChoice;

  InterviewQuestion get _current => _questions[_index];

  // ---- Setup ----

  Future<void> _start() async {
    if (!_setupFormKey.currentState!.validate()) return;
    final role = _role;
    final result = await runBusy(
      'Preparing role-specific interview questions…',
      () => _backend.startInterview(role),
    );
    if (result == null || !mounted) return;
    setState(() {
      _session = result.session;
      _questions = result.questions;
      _index = 0;
      _feedback.clear();
      _answers.clear();
      _resetAnswerState();
      _stage = _Stage.question;
    });
  }

  void _resetAnswerState() {
    _recordState = _RecordState.idle;
    _elapsed = Duration.zero;
    _hasTranscript = false;
    _transcript.clear();
    _micDenied = false;
  }

  // ---- Recording & transcription (FR19, FR20) ----

  Future<void> _startRecording() async {
    try {
      await _stt.startRecording();
      if (!mounted) return;
      setState(() {
        _micDenied = false;
        _hasTranscript = false;
        _transcript.clear();
        _recordState = _RecordState.recording;
        _elapsed = Duration.zero;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsed += const Duration(seconds: 1));
        if (_elapsed >= AppConstants.maxRecordingDuration) _stopRecording();
      });
    } catch (e) {
      if (!mounted) return;
      final error = AppException.from(e);
      if (error.reason == 'microphone-denied') {
        setState(() => _micDenied = true);
      } else {
        showError(context, error);
      }
    }
  }

  Future<void> _stopRecording() async {
    if (_recordState != _RecordState.recording) return;
    _timer?.cancel();
    setState(() => _recordState = _RecordState.transcribing);
    try {
      final text = await _stt.stopAndTranscribe();
      if (!mounted) return;
      setState(() {
        _transcript.text = text;
        _hasTranscript = true;
        _recordState = _RecordState.idle;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _recordState = _RecordState.idle);
      // The recording is not kept, so the user records the answer again.
      showError(context, e);
    }
  }

  // ---- Evaluation (FR21, FR22) ----

  Future<void> _submitAnswer() async {
    final transcript = _transcript.text.trim();
    if (transcript.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length <
        3) {
      showError(
        context,
        const AppException('Your answer is too short. Please record it again.'),
      );
      return;
    }
    final session = _session!;
    final question = _current;
    final result = await runBusy(
      'Evaluating your answer…',
      () => _backend.submitAnswer(
        sessionId: session.sessionId,
        questionId: question.questionId,
        transcript: transcript,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _answers[question.questionId] = result.answer;
      _feedback[question.questionId] = result.feedback;
      _stage = _Stage.feedback;
    });
  }

  Future<void> _next() async {
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _resetAnswerState();
        _stage = _Stage.question;
      });
      return;
    }
    final session = _session!;
    final completed = await runBusy(
      'Calculating your overall interview result…',
      () => _backend.completeInterview(session.sessionId),
    );
    if (completed == null || !mounted) return;
    setState(() {
      _session = completed;
      _stage = _Stage.result;
    });
    unawaited(context.read<AppState>().refreshHistory());
  }

  Future<bool> _confirmEnd() async {
    final ok = await confirmAction(
      context,
      title: 'End interview?',
      message:
          'Your interview will be marked as cancelled. Answers already evaluated '
          'remain available in Result History.',
      confirmLabel: 'End interview',
    );
    if (!ok) return false;
    await _stt.cancel();
    final session = _session;
    if (session != null) {
      try {
        await _backend.cancelInterview(session.sessionId);
      } catch (_) {
        // The session simply stays "In Progress" if this fails.
      }
    }
    if (!mounted) return false;
    _timer?.cancel();
    setState(() {
      _session = null;
      _stage = _Stage.setup;
      _resetAnswerState();
    });
    unawaited(context.read<AppState>().refreshHistory());
    return true;
  }

  void _practiseAgain() {
    setState(() {
      _session = null;
      _questions = [];
      _feedback.clear();
      _answers.clear();
      _resetAnswerState();
      _stage = _Stage.setup;
    });
  }

  // ---- UI ----

  bool get _inProgress =>
      _stage == _Stage.question || _stage == _Stage.feedback;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_inProgress,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ended = await _confirmEnd();
        if (ended && context.mounted) context.pop();
      },
      child: LoadingOverlay(
        visible: busy,
        message: busyMessage,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Mock Interview'),
            actions: [
              if (_inProgress)
                TextButton(
                  onPressed: busy || _recordState != _RecordState.idle
                      ? null
                      : _confirmEnd,
                  child: const Text(
                    'End',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
            ],
          ),
          body: switch (_stage) {
            _Stage.setup => _buildSetup(),
            _Stage.question => _buildQuestion(),
            _Stage.feedback => _buildFeedback(),
            _Stage.result => _buildResult(),
          },
        ),
      ),
    );
  }

  Widget _buildSetup() {
    return Form(
      key: _setupFormKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const PageHero(
            description:
                'Practise answering role-specific interview questions out loud.',
            icon: Icons.mic_none_rounded,
            accent: Color(0xFFFF8FAB),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            key: ValueKey(_roleChoice),
            initialValue: _roleChoice,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Job role',
              prefixIcon: Icon(Icons.work_outline),
            ),
            items: [
              ...AppConstants.defaultJobRoles.map(
                (e) => DropdownMenuItem(value: e, child: Text(e)),
              ),
              const DropdownMenuItem(
                value: _otherRole,
                child: Text('Other (enter a job role)'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _roleChoice = v);
            },
          ),
          if (_roleChoice == _otherRole) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _customRole,
              maxLength: AppConstants.maxJobRoleChars,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Enter job role',
                hintText: 'e.g. Junior Mobile Developer',
              ),
              validator: Validators.jobRole,
            ),
          ],
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(
                  icon: Icons.format_list_numbered,
                  text:
                      '${AppConstants.interviewQuestionCount} questions, one at a time',
                ),
                const _InfoRow(
                  icon: Icons.mic_none_rounded,
                  text:
                      'Record each answer. Microphone permission is required.',
                ),
                const _InfoRow(
                  icon: Icons.text_snippet_outlined,
                  text:
                      'Your recording is converted to text and then evaluated by AI. '
                      'The audio itself is not stored.',
                ),
                _InfoRow(
                  icon: Icons.timer_outlined,
                  text:
                      'Up to ${AppConstants.maxRecordingDuration.inMinutes} minutes per answer',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: busy ? null : _start,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start Interview'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestion() {
    final recording = _recordState == _RecordState.recording;
    final transcribing = _recordState == _RecordState.transcribing;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _ProgressHeader(index: _index, total: _questions.length),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Text(
            _current.questionText,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: Column(
            children: [
              Text(
                formatDuration(_elapsed),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: recording ? AppColors.danger : AppColors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 12),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 112,
                height: 112,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (recording ? AppColors.danger : AppColors.primary)
                      .withValues(alpha: recording ? 0.16 : 0.22),
                ),
                child: transcribing
                    ? const CircularProgressIndicator(strokeWidth: 5)
                    : FloatingActionButton.large(
                        heroTag: null,
                        elevation: 0,
                        shape: const CircleBorder(),
                        backgroundColor: recording
                            ? AppColors.danger
                            : AppColors.ink,
                        foregroundColor: recording
                            ? Colors.white
                            : AppColors.primary,
                        onPressed: busy
                            ? null
                            : (recording ? _stopRecording : _startRecording),
                        tooltip: recording
                            ? 'Stop recording'
                            : 'Start recording',
                        child: Icon(
                          recording ? Icons.stop_rounded : Icons.mic_rounded,
                          size: 40,
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Text(
                transcribing
                    ? 'Converting your answer to text…'
                    : recording
                    ? 'Recording… tap to stop'
                    : _hasTranscript
                    ? 'Tap to record again'
                    : 'Tap to start recording your answer',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        if (_micDenied) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Microphone access is required to record your answer. Please enable '
                  'it in Settings > Apps > CareerMate > Permissions, then try again.',
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: _startRecording,
                      child: const Text('Try again'),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _confirmEnd,
                      child: const Text('End interview'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (_hasTranscript) ...[
          const SizedBox(height: 20),
          TextField(
            controller: _transcript,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Transcript',
              helperText:
                  'You can correct any words that were transcribed wrongly',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: busy || _recordState != _RecordState.idle
                ? null
                : _submitAnswer,
            child: const Text('Submit Answer'),
          ),
        ],
      ],
    );
  }

  Widget _buildFeedback() {
    final fb = _feedback[_current.questionId]!;
    final answer = _answers[_current.questionId]!;
    final isLast = _index >= _questions.length - 1;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _ProgressHeader(index: _index, total: _questions.length),
        const SizedBox(height: 12),
        ...spaced([
          ScoreHeaderCard(
            score: fb.answerScore,
            label: 'Answer score',
            title: _current.questionText,
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your answer (transcript)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(answer.transcript),
              ],
            ),
          ),
          BulletSection(
            title: 'Strengths',
            items: fb.strengths,
            tone: ResultTone.positive,
          ),
          BulletSection(
            title: 'Weaknesses',
            items: fb.weaknesses,
            tone: ResultTone.negative,
          ),
          BulletSection(
            title: 'Improvement suggestions',
            items: fb.suggestions,
            tone: ResultTone.info,
          ),
          ElevatedButton(
            onPressed: busy ? null : _next,
            child: Text(isLast ? 'View Overall Result' : 'Next Question'),
          ),
        ]),
      ],
    );
  }

  Widget _buildResult() {
    final detail = InterviewSessionDetail(
      session: _session!,
      items: [
        for (final q in _questions)
          AnsweredQuestion(
            question: q,
            answer: _answers[q.questionId],
            feedback: _feedback[q.questionId],
          ),
      ],
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        InterviewResultView(detail: detail),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _practiseAgain,
          child: const Text('Practise Again'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => context.go('/history'),
                child: const Text('View History'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () => context.go('/home'),
                child: const Text('Dashboard'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({required this.index, required this.total});

  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Question ${index + 1} of $total',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= index ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, color: AppColors.interview, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(text, style: const TextStyle(height: 1.4)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Overall Interview Result Interface (Section 4.8.6 d), shared with Result History.
class InterviewResultView extends StatelessWidget {
  const InterviewResultView({super.key, required this.detail});

  final InterviewSessionDetail detail;

  @override
  Widget build(BuildContext context) {
    final session = detail.session;
    final answered = detail.items.where((i) => i.feedback != null).length;
    final summary = InterviewSummary.fromFeedback(detail.feedback);
    final secondary = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        ScoreHeaderCard(
          score: session.overallScore,
          label: 'Overall',
          leading: const IconBadge(
            icon: Icons.cancel_outlined,
            color: AppColors.textSecondary,
            size: 64,
          ),
          title: session.jobRole,
          lines: [
            '${session.status} · $answered of ${detail.items.length} questions answered',
            formatDateTime(session.completedAt ?? session.startedAt),
          ],
        ),
        BulletSection(
          title: 'Strongest performance areas',
          items: summary.strongestAreas,
          tone: ResultTone.positive,
        ),
        BulletSection(
          title: 'Main areas for improvement',
          items: summary.improvementAreas,
          tone: ResultTone.negative,
        ),
        BulletSection(
          title: 'Recommended practice focus',
          items: summary.practiceFocus,
          tone: ResultTone.info,
        ),
        const SectionHeader(title: 'Answer feedback'),
        for (final item in detail.items)
          AppCard(
            padding: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                leading: item.feedback == null
                    ? const IconBadge(
                        icon: Icons.remove_rounded,
                        color: AppColors.textSecondary,
                        size: 36,
                      )
                    : SizedBox(
                        width: 44,
                        child: Center(
                          child: ScorePill(score: item.feedback!.answerScore),
                        ),
                      ),
                title: Text(
                  'Q${item.question.sequenceNumber}. ${item.question.questionText}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  item.feedback == null
                      ? 'Not answered'
                      : 'Score ${item.feedback!.answerScore.round()}',
                  style: secondary,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.answer != null) ...[
                    const Text(
                      'Transcript',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(item.answer!.transcript),
                    const SizedBox(height: 12),
                  ],
                  if (item.feedback != null)
                    ...spaced([
                      BulletSection(
                        title: 'Strengths',
                        items: item.feedback!.strengths,
                        tone: ResultTone.positive,
                      ),
                      BulletSection(
                        title: 'Weaknesses',
                        items: item.feedback!.weaknesses,
                        tone: ResultTone.negative,
                      ),
                      BulletSection(
                        title: 'Improvement suggestions',
                        items: item.feedback!.suggestions,
                        tone: ResultTone.info,
                      ),
                    ], gap: 8),
                ],
              ),
            ),
          ),
        const AiDisclaimerBanner(),
      ]),
    );
  }
}
