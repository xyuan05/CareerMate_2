import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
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
import '../../models/resume.dart';
import '../../models/resume_analysis.dart';
import '../../providers/app_state.dart';

/// Resume Analysis Interfaces (Section 4.8.3): upload, analyse and view feedback.
class ResumeScreen extends StatefulWidget {
  const ResumeScreen({super.key});

  @override
  State<ResumeScreen> createState() => _ResumeScreenState();
}

class _ResumeScreenState extends State<ResumeScreen> with BusyStateMixin {
  String? _selectedId;
  String? _fileError;
  ({String name, int size})? _lastSelected;

  Future<void> _pickAndUpload() async {
    setState(() => _fileError = null);
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    if (!mounted || picked == null || picked.files.isEmpty) return;

    final file = picked.files.first;
    final error = Validators.resumeFile(
      fileName: file.name,
      sizeBytes: file.size,
    );
    setState(() => _lastSelected = (name: file.name, size: file.size));
    if (error != null) {
      setState(() => _fileError = error);
      return;
    }
    final bytes = file.bytes;
    if (bytes == null) {
      setState(
        () =>
            _fileError = 'The file could not be read. Please select it again.',
      );
      return;
    }

    final app = context.read<AppState>();
    final resume = await runBusy(
      'Uploading resume and extracting text…',
      () => app.uploadResume(fileName: file.name, bytes: bytes),
      successMessage: 'Resume uploaded successfully',
    );
    if (resume != null && mounted)
      setState(() => _selectedId = resume.resumeId);
  }

  Future<void> _analyse(Resume resume) async {
    final app = context.read<AppState>();
    setState(() => _selectedId = resume.resumeId);
    await runBusy(
      'Analysing your resume and generating suggestions…',
      () => app.analyseResume(resume.resumeId),
      successMessage: 'Resume analysis completed and saved',
    );
  }

  Future<void> _delete(Resume resume) async {
    final ok = await confirmAction(
      context,
      title: 'Delete resume?',
      message:
          '"${resume.fileName}" and the analyses and compatibility results created '
          'from it will be permanently deleted.',
    );
    if (!ok || !mounted) return;
    final app = context.read<AppState>();
    await runBusy(
      'Deleting resume…',
      () => app.deleteResume(resume.resumeId),
      successMessage: 'Resume deleted',
    );
    if (mounted && _selectedId == resume.resumeId)
      setState(() => _selectedId = null);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final analysis = app.latestAnalysis;

    return LoadingOverlay(
      visible: busy,
      message: busyMessage,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: app.refreshResumes,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                const TabTitle(title: 'Resume Analysis'),
                const PageHero(
                  description:
                      'Upload your resume in PDF format. CareerMate will extract the text and '
                      'use AI to score it and suggest improvements.',
                  icon: Icons.description_outlined,
                  accent: Color(0xFFA5A5FF),
                ),
                const SizedBox(height: 16),
                _UploadCard(
                  busy: busy,
                  error: _fileError,
                  lastSelected: _lastSelected,
                  onPick: _pickAndUpload,
                ),
                const SizedBox(height: 24),
                const SectionHeader(title: 'My resumes'),
                if (!app.resumesLoaded)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (app.resumes.isEmpty)
                  const EmptyState(
                    icon: Icons.description_outlined,
                    message: 'You have not uploaded a resume yet.',
                  )
                else
                  ...app.resumes.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ResumeTile(
                        resume: r,
                        selected: r.resumeId == _selectedId,
                        busy: busy,
                        onAnalyse: () => _analyse(r),
                        onDelete: () => _delete(r),
                      ),
                    ),
                  ),
                if (analysis != null) ...[
                  const SizedBox(height: 20),
                  ResumeAnalysisView(analysis: analysis),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: busy
                              ? null
                              : () {
                                  final resume = app.resumes
                                      .where(
                                        (r) => r.resumeId == analysis.resumeId,
                                      )
                                      .firstOrNull;
                                  if (resume != null) _analyse(resume);
                                },
                          child: const Text('Analyse Again'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => context.go('/history'),
                          child: const Text('View History'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UploadCard extends StatelessWidget {
  const _UploadCard({
    required this.busy,
    required this.error,
    required this.lastSelected,
    required this.onPick,
  });

  final bool busy;
  final String? error;
  final ({String name, int size})? lastSelected;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
        decoration: BoxDecoration(
          color: AppColors.resume.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: (error != null ? AppColors.danger : AppColors.resume)
                .withValues(alpha: 0.35),
            width: 1.4,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: IconBadge(
                icon: Icons.cloud_upload_outlined,
                color: AppColors.resume,
                size: 56,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'File requirements',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'PDF format only · Maximum ${AppConstants.maxResumeBytes ~/ (1024 * 1024)} MB · '
              'Text-based (not a scanned image)',
              textAlign: TextAlign.center,
              style: secondary,
            ),
            if (lastSelected != null) ...[
              const SizedBox(height: 10),
              Text(
                'Selected: ${lastSelected!.name} (${formatFileSize(lastSelected!.size)})',
                textAlign: TextAlign.center,
                style: secondary,
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: busy ? null : onPick,
              icon: const Icon(Icons.upload_file),
              label: const Text('Select PDF Resume'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResumeTile extends StatelessWidget {
  const _ResumeTile({
    required this.resume,
    required this.selected,
    required this.busy,
    required this.onAnalyse,
    required this.onDelete,
  });

  final Resume resume;
  final bool selected;
  final bool busy;
  final VoidCallback onAnalyse;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      borderColor: selected ? AppColors.primary : null,
      borderWidth: 2,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          const IconBadge(
            icon: Icons.picture_as_pdf_outlined,
            color: AppColors.danger,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resume.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  'Uploaded ${formatDate(resume.uploadedAt)} · ${resume.wordCount} words',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete resume',
            onPressed: busy ? null : onDelete,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.textSecondary,
            ),
          ),
          ElevatedButton(
            onPressed: busy ? null : onAnalyse,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: const Text('Analyse'),
          ),
        ],
      ),
    );
  }
}

/// Resume Analysis Result Interface (Section 4.8.3 c), shared with Result History.
class ResumeAnalysisView extends StatelessWidget {
  const ResumeAnalysisView({super.key, required this.analysis});

  final ResumeAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        ScoreHeaderCard(
          score: analysis.resumeScore,
          label: 'Resume score',
          title: analysis.fileName,
          lines: ['Analysed ${formatDateTime(analysis.createdAt)}'],
        ),
        BulletSection(
          title: 'Strengths',
          items: analysis.strengths,
          tone: ResultTone.positive,
        ),
        BulletSection(
          title: 'Weaknesses',
          items: analysis.weaknesses,
          tone: ResultTone.negative,
        ),
        BulletSection(
          title: 'Improvement suggestions',
          items: analysis.suggestions,
          tone: ResultTone.info,
        ),
        const AiDisclaimerBanner(),
      ]),
    );
  }
}
