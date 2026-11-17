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
import '../../models/compatibility_result.dart';
import '../../providers/app_state.dart';

/// Resume-Job Compatibility Interfaces (Section 4.8.4, FR12 - FR15).
class CompatibilityScreen extends StatefulWidget {
  const CompatibilityScreen({super.key});

  @override
  State<CompatibilityScreen> createState() => _CompatibilityScreenState();
}

class _CompatibilityScreenState extends State<CompatibilityScreen>
    with BusyStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _jd = TextEditingController();
  String? _resumeId;

  @override
  void dispose() {
    _jd.dispose();
    super.dispose();
  }

  Future<void> _assess() async {
    if (!_formKey.currentState!.validate()) return;
    final app = context.read<AppState>();
    final resumeId = _resumeId!;
    final jd = _jd.text.trim();
    await runBusy(
      'Comparing your resume with the job requirements…',
      () => app.assessCompatibility(resumeId: resumeId, jobDescription: jd),
      successMessage: 'Compatibility assessment completed and saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final result = app.latestCompatibility;
    // Default to the most recent resume, and drop a selection that was deleted.
    if (_resumeId == null || !app.resumes.any((r) => r.resumeId == _resumeId)) {
      _resumeId = app.resumes.isEmpty ? null : app.resumes.first.resumeId;
    }

    return LoadingOverlay(
      visible: busy,
      message: busyMessage,
      child: Scaffold(
        appBar: AppBar(title: const Text('Compatibility Assessment')),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const PageHero(
                description:
                    'Select a resume and paste the job description to see how well you match.',
                icon: Icons.compare_arrows_rounded,
                accent: Color(0xFF5EE0CF),
              ),
              const SizedBox(height: 20),
              if (app.resumesLoaded && app.resumes.isEmpty)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          IconBadge(
                            icon: Icons.upload_file_rounded,
                            color: AppColors.resume,
                            size: 40,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'You need to upload a PDF resume before checking compatibility.',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: () => context.go('/resume'),
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Upload Resume'),
                      ),
                    ],
                  ),
                )
              else ...[
                DropdownButtonFormField<String>(
                  key: ValueKey(_resumeId),
                  initialValue: _resumeId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Resume',
                    prefixIcon: Icon(Icons.picture_as_pdf_outlined),
                  ),
                  items: app.resumes
                      .map(
                        (r) => DropdownMenuItem(
                          value: r.resumeId,
                          child: Text(
                            '${r.fileName} · ${formatDate(r.uploadedAt)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: busy ? null : (v) => setState(() => _resumeId = v),
                  validator: (v) => v == null ? 'Please select a resume' : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.go('/resume'),
                    child: const Text('Upload a new resume'),
                  ),
                ),
              ],
              TextFormField(
                controller: _jd,
                minLines: 8,
                maxLines: 14,
                maxLength: AppConstants.maxJobDescriptionChars,
                decoration: const InputDecoration(
                  labelText: 'Job description',
                  alignLabelWithHint: true,
                  hintText:
                      'Paste the job title, responsibilities and requirements here…',
                  helperText:
                      'Include the requirements section for the best result',
                ),
                validator: Validators.jobDescription,
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: busy || app.resumes.isEmpty ? null : _assess,
                icon: const Icon(Icons.compare_arrows),
                label: const Text('Analyse Compatibility'),
              ),
              if (result != null) ...[
                const SizedBox(height: 24),
                CompatibilityResultView(result: result),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.go('/resume'),
                        child: const Text('Improve Resume'),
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
    );
  }
}

/// Compatibility Result Interface (Section 4.8.4 b), shared with Result History.
class CompatibilityResultView extends StatelessWidget {
  const CompatibilityResultView({super.key, required this.result});

  final CompatibilityResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        ScoreHeaderCard(
          score: result.compatibilityScore,
          label: 'Compatibility',
          title: result.fileName == null ? null : 'Resume: ${result.fileName}',
          lines: ['Assessed ${formatDateTime(result.createdAt)}'],
        ),
        TagSection(
          title: 'Matched skills',
          items: result.matchedSkills,
          tone: ResultTone.positive,
        ),
        BulletSection(
          title: 'Matched job requirements',
          items: result.matchedRequirements,
          tone: ResultTone.positive,
        ),
        TagSection(
          title: 'Skill gaps',
          items: result.skillGaps,
          tone: ResultTone.negative,
          emptyText: 'No major skill gaps identified',
        ),
        BulletSection(
          title: 'Improvement suggestions',
          items: result.suggestions,
          tone: ResultTone.info,
        ),
        const AiDisclaimerBanner(),
      ]),
    );
  }
}
