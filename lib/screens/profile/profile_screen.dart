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

/// The editable parts of the profile. Each one is shown as a card and edited on its own.
enum ProfileSection {
  personal('Personal information', Icons.badge_outlined, AppColors.resume),
  education('Education', Icons.school_outlined, AppColors.compatibility),
  skills('Skills', Icons.bolt_rounded, AppColors.recommendation),
  experience('Experience', Icons.work_history_outlined, AppColors.interview),
  interests('Career interests', Icons.interests_outlined, AppColors.info),
  roles('Preferred job roles', Icons.work_outline_rounded, AppColors.history);

  const ProfileSection(this.title, this.icon, this.color);

  final String title;
  final IconData icon;
  final Color color;
}

const _interestSuggestions = [
  'Software Development',
  'Data & Analytics',
  'Design',
  'Cybersecurity',
  'Cloud Computing',
  'Marketing',
];

/// Profile Management Interface (Section 4.8.2 b, FR05): view the profile and edit
/// each section.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with BusyStateMixin {
  Future<void> _edit(ProfileSection section) async {
    final app = context.read<AppState>();
    final updated = await showModalBottomSheet<UserProfile>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // Cover the bottom navigation bar so tabs can't be switched mid-edit.
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => _SectionEditor(section: section, profile: app.profile),
    );
    if (updated == null || !mounted) return;
    await runBusy(
      'Saving profile…',
      () => app.saveProfile(updated),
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
    if (ok && mounted) await context.read<AppState>().logout();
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
    final app = context.read<AppState>();
    await runBusy('Deleting account…', app.deleteAccount, retryable: false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;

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
                child: RefreshIndicator(
                  onRefresh: app.loadAccount,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [
                      const TabTitle(title: 'Profile'),
                      _ProfileHeader(
                        name: p.fullName,
                        email: app.user?.email,
                        completeness: p.completeness,
                        onEdit: busy
                            ? null
                            : () => _edit(ProfileSection.personal),
                      ),
                      const SizedBox(height: 20),
                      _SectionCard(
                        section: ProfileSection.personal,
                        isEmpty: false,
                        onEdit: busy
                            ? null
                            : () => _edit(ProfileSection.personal),
                        child: Column(
                          children: [
                            _InfoRow(
                              label: 'Full name',
                              value: p.fullName.isEmpty
                                  ? 'Not added yet'
                                  : p.fullName,
                              muted: p.fullName.isEmpty,
                            ),
                            const SizedBox(height: 12),
                            _InfoRow(
                              label: 'Email',
                              value: app.user?.email ?? '-',
                              trailing: const Tooltip(
                                message:
                                    'Your sign-in email cannot be changed here',
                                child: Icon(
                                  Icons.lock_outline_rounded,
                                  size: 16,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _SectionCard(
                        section: ProfileSection.education,
                        isEmpty: p.education.isEmpty,
                        emptyText:
                            'Add your degree, institution and graduation year.',
                        onEdit: busy
                            ? null
                            : () => _edit(ProfileSection.education),
                        child: Text(
                          p.education,
                          style: const TextStyle(height: 1.45),
                        ),
                      ),
                      _SectionCard(
                        section: ProfileSection.skills,
                        isEmpty: p.skills.isEmpty,
                        emptyText:
                            'Add skills to get better job-role recommendations.',
                        onEdit: busy
                            ? null
                            : () => _edit(ProfileSection.skills),
                        child: _ChipList(
                          values: p.skills,
                          color: ProfileSection.skills.color,
                        ),
                      ),
                      _SectionCard(
                        section: ProfileSection.experience,
                        isEmpty: p.experience.isEmpty,
                        emptyText:
                            'Add internships, part-time work or projects.',
                        onEdit: busy
                            ? null
                            : () => _edit(ProfileSection.experience),
                        child: Text(
                          p.experience,
                          style: const TextStyle(height: 1.45),
                        ),
                      ),
                      _SectionCard(
                        section: ProfileSection.interests,
                        isEmpty: p.careerInterests.isEmpty,
                        emptyText: 'Add the areas you would like to work in.',
                        onEdit: busy
                            ? null
                            : () => _edit(ProfileSection.interests),
                        child: _ChipList(
                          values: p.careerInterests,
                          color: ProfileSection.interests.color,
                        ),
                      ),
                      _SectionCard(
                        section: ProfileSection.roles,
                        isEmpty: p.preferredJobRoles.isEmpty,
                        emptyText: 'Add job roles you are aiming for.',
                        onEdit: busy ? null : () => _edit(ProfileSection.roles),
                        child: _ChipList(
                          values: p.preferredJobRoles,
                          color: ProfileSection.roles.color,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const SectionHeader(title: 'Account'),
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _AccountAction(
                              icon: Icons.logout_rounded,
                              label: 'Log out',
                              color: AppColors.text,
                              onTap: busy ? null : _logout,
                            ),
                            const Divider(indent: 64),
                            _AccountAction(
                              icon: Icons.delete_forever_outlined,
                              label: 'Delete account and all data',
                              color: AppColors.danger,
                              onTap: busy ? null : _deleteAccount,
                            ),
                          ],
                        ),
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
    required this.onEdit,
  });

  final String name;
  final String? email;
  final double completeness;
  final VoidCallback? onEdit;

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
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onEdit,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit personal information'),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.section,
    required this.isEmpty,
    required this.onEdit,
    required this.child,
    this.emptyText = '',
  });

  final ProfileSection section;
  final bool isEmpty;
  final String emptyText;
  final VoidCallback? onEdit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(icon: section.icon, color: section.color, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    section.title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: onEdit,
                  icon: Icon(
                    isEmpty ? Icons.add_rounded : Icons.edit_outlined,
                    size: 18,
                  ),
                  label: Text(isEmpty ? 'Add' : 'Edit'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: isEmpty
                  ? Text(
                      emptyText,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    )
                  : child,
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.muted = false,
    this.trailing,
  });

  final String label;
  final String value;
  final bool muted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: muted ? AppColors.textSecondary : AppColors.text,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _ChipList extends StatelessWidget {
  const _ChipList({required this.values, required this.color});

  final List<String> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              v,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }
}

class _AccountAction extends StatelessWidget {
  const _AccountAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: IconBadge(icon: icon, color: color, size: 36),
      title: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Bottom sheet that edits one profile section and returns the updated profile.
class _SectionEditor extends StatefulWidget {
  const _SectionEditor({required this.section, required this.profile});

  final ProfileSection section;
  final UserProfile profile;

  @override
  State<_SectionEditor> createState() => _SectionEditorState();
}

class _SectionEditorState extends State<_SectionEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _text;
  late List<String> _values;

  ProfileSection get _section => widget.section;

  /// The backend requires a full name, so ask for it with any section until it is set.
  bool get _needsName =>
      _section == ProfileSection.personal ||
      widget.profile.fullName.trim().isEmpty;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _name = TextEditingController(text: p.fullName);
    _text = TextEditingController(
      text: switch (_section) {
        ProfileSection.education => p.education,
        ProfileSection.experience => p.experience,
        _ => '',
      },
    );
    _values = List.of(switch (_section) {
      ProfileSection.skills => p.skills,
      ProfileSection.interests => p.careerInterests,
      ProfileSection.roles => p.preferredJobRoles,
      _ => const <String>[],
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _text.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    var p = widget.profile.copyWith(fullName: _name.text.trim());
    p = switch (_section) {
      ProfileSection.personal => p,
      ProfileSection.education => p.copyWith(education: _text.text.trim()),
      ProfileSection.experience => p.copyWith(experience: _text.text.trim()),
      ProfileSection.skills => p.copyWith(skills: _values),
      ProfileSection.interests => p.copyWith(careerInterests: _values),
      ProfileSection.roles => p.copyWith(preferredJobRoles: _values),
    };
    Navigator.of(context).pop(p);
  }

  Widget _body() {
    return switch (_section) {
      ProfileSection.personal => const SizedBox.shrink(),
      ProfileSection.education => TextFormField(
        controller: _text,
        maxLines: 3,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Education',
          alignLabelWithHint: true,
          hintText: 'e.g. Bachelor of Software Engineering, TAR UMT (2026)',
        ),
      ),
      ProfileSection.experience => TextFormField(
        controller: _text,
        maxLines: 5,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Experience',
          alignLabelWithHint: true,
          hintText: 'Internships, part-time work or projects',
        ),
      ),
      ProfileSection.skills => _ChipEditor(
        values: _values,
        suggestions: AppConstants.commonSkills,
        hint: 'Add a skill',
        onChanged: (v) => setState(() => _values = v),
      ),
      ProfileSection.interests => _ChipEditor(
        values: _values,
        suggestions: _interestSuggestions,
        hint: 'Add a career interest',
        onChanged: (v) => setState(() => _values = v),
      ),
      ProfileSection.roles => _ChipEditor(
        values: _values,
        suggestions: AppConstants.defaultJobRoles,
        hint: 'Add a job role',
        onChanged: (v) => setState(() => _values = v),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  IconBadge(
                    icon: _section.icon,
                    color: _section.color,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Edit ${_section.title.toLowerCase()}',
                      style: textTheme.titleLarge?.copyWith(fontSize: 19),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (_needsName) ...[
                TextFormField(
                  controller: _name,
                  autofocus: _section == ProfileSection.personal,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    helperText: _section == ProfileSection.personal
                        ? null
                        : 'Your full name is required to save your profile',
                  ),
                  validator: Validators.fullName,
                  onFieldSubmitted: (_) {
                    if (_section == ProfileSection.personal) _save();
                  },
                ),
                if (_section != ProfileSection.personal)
                  const SizedBox(height: 16),
              ],
              _body(),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _save,
                child: const Text('Save Changes'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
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
        if (widget.values.isNotEmpty) ...[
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
          const SizedBox(height: 12),
        ],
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
          const SizedBox(height: 12),
          Text(
            'Suggestions',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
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
