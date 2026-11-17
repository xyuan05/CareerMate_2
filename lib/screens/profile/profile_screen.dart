import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/feedback_widgets.dart';
import '../../core/widgets/loading_overlay.dart';
import '../../core/widgets/page_hero.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';

/// Profile Management Interface (Section 4.8.2 b, FR05).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with BusyStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _education = TextEditingController();
  final _experience = TextEditingController();
  List<String> _skills = [];
  List<String> _interests = [];
  List<String> _roles = [];
  bool _synced = false;
  late final AppState _app;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>();
    _app.addListener(_syncFromState);
    _syncFromState();
  }

  /// The profile loads asynchronously after sign-in; fill the form once it arrives.
  void _syncFromState() {
    if (_synced || !_app.profileLoaded) return;
    _synced = true;
    final p = _app.profile;
    _name.text = p.fullName;
    _education.text = p.education;
    _experience.text = p.experience;
    _skills = List.of(p.skills);
    _interests = List.of(p.careerInterests);
    _roles = List.of(p.preferredJobRoles);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _app.removeListener(_syncFromState);
    _name.dispose();
    _education.dispose();
    _experience.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await runBusy(
      'Saving profile…',
      () => _app.saveProfile(
        UserProfile(
          fullName: _name.text.trim(),
          education: _education.text.trim(),
          skills: _skills,
          experience: _experience.text.trim(),
          careerInterests: _interests,
          preferredJobRoles: _roles,
        ),
      ),
      successMessage: 'Profile saved successfully',
    );
  }

  Future<void> _logout() async {
    final ok = await confirmAction(
      context,
      title: 'Log out?',
      message: 'You will need to sign in again to access your results.',
      confirmLabel: 'Log out',
      destructive: false,
    );
    if (ok) await _app.logout();
  }

  Future<void> _deleteAccount() async {
    final ok = await confirmAction(
      context,
      title: 'Delete account?',
      message:
          'This permanently deletes your profile, uploaded resumes, all results and '
          'interview records, and your account. This cannot be undone.',
      confirmLabel: 'Delete account',
    );
    if (!ok || !mounted) return;
    await runBusy('Deleting account…', _app.deleteAccount, retryable: false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return LoadingOverlay(
      visible: busy,
      message: busyMessage,
      child: Scaffold(
        body: !app.profileLoaded
            ? Center(
                child: app.accountError != null
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: ErrorPanel(
                          error: app.accountError!,
                          onRetry: app.loadAccount,
                        ),
                      )
                    : const CircularProgressIndicator(),
              )
            : SafeArea(
                bottom: false,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [
                      const TabTitle(title: 'Profile'),
                      _ProfileHeader(
                        name: _name.text,
                        email: app.user?.email,
                        completeness: app.profile.completeness,
                      ),
                      const SizedBox(height: 16),
                      _Section(
                        title: 'Personal information',
                        child: TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                          ),
                          validator: Validators.fullName,
                        ),
                      ),
                      _Section(
                        title: 'Education',
                        child: TextFormField(
                          controller: _education,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText:
                                'e.g. Bachelor of Software Engineering, TAR UMT (2026)',
                          ),
                        ),
                      ),
                      _Section(
                        title: 'Skills',
                        child: _ChipEditor(
                          values: _skills,
                          suggestions: AppConstants.commonSkills,
                          hint: 'Add a skill',
                          onChanged: (v) => setState(() => _skills = v),
                        ),
                      ),
                      _Section(
                        title: 'Experience',
                        child: TextFormField(
                          controller: _experience,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            hintText: 'Internships, part-time work or projects',
                          ),
                        ),
                      ),
                      _Section(
                        title: 'Career interests',
                        child: _ChipEditor(
                          values: _interests,
                          suggestions: const [
                            'Software Development',
                            'Data & Analytics',
                            'Design',
                            'Cybersecurity',
                            'Cloud Computing',
                            'Marketing',
                          ],
                          hint: 'Add a career interest',
                          onChanged: (v) => setState(() => _interests = v),
                        ),
                      ),
                      _Section(
                        title: 'Preferred job roles',
                        child: _ChipEditor(
                          values: _roles,
                          suggestions: AppConstants.defaultJobRoles,
                          hint: 'Add a job role',
                          onChanged: (v) => setState(() => _roles = v),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: busy ? null : _save,
                        child: const Text('Save Changes'),
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: busy ? null : _logout,
                        icon: const Icon(Icons.logout),
                        label: const Text('Log out'),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: busy ? null : _deleteAccount,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.danger,
                        ),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Delete account and all data'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.email,
    required this.completeness,
  });

  final String name;
  final String? email;
  final double completeness;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final percent = (completeness * 100).round();
    return PageHero(
      title: trimmed.isEmpty ? 'Your profile' : trimmed,
      description: email ?? '',
      trailing: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppColors.goldGradient,
        ),
        child: trimmed.isEmpty
            ? const Icon(Icons.person_rounded, color: AppColors.ink, size: 28)
            : Text(
                trimmed[0].toUpperCase(),
                style: Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(color: AppColors.ink),
              ),
      ),
      bottom: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: completeness,
                minHeight: 6,
                color: AppColors.primary,
                backgroundColor: Colors.white.withValues(alpha: 0.12),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '$percent% complete',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Editable list of tags with quick-add suggestions.
class _ChipEditor extends StatefulWidget {
  const _ChipEditor({
    required this.values,
    required this.suggestions,
    required this.hint,
    required this.onChanged,
  });

  final List<String> values;
  final List<String> suggestions;
  final String hint;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_ChipEditor> createState() => _ChipEditorState();
}

class _ChipEditorState extends State<_ChipEditor> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  bool _contains(String value) =>
      widget.values.any((v) => v.toLowerCase() == value.toLowerCase());

  void _add(String raw) {
    final value = raw.trim();
    if (value.isEmpty || value.length > 60 || _contains(value)) {
      _input.clear();
      return;
    }
    widget.onChanged([...widget.values, value]);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.suggestions.where((s) => !_contains(s)).take(8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.values.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.values
                .map(
                  (v) => InputChip(
                    label: Text(v),
                    backgroundColor: AppColors.primarySoft,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.5),
                    ),
                    labelStyle: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                    deleteIconColor: AppColors.ink,
                    onDeleted: () => widget.onChanged(
                      widget.values.where((e) => e != v).toList(),
                    ),
                  ),
                )
                .toList(),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  isDense: true,
                ),
                onSubmitted: _add,
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.ink,
                foregroundColor: AppColors.primary,
                minimumSize: const Size(46, 46),
              ),
              onPressed: () => _add(_input.text),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (remaining.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: remaining
                .map(
                  (s) => ActionChip(
                    label: Text('+ $s'),
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.border),
                    onPressed: () => _add(s),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}
