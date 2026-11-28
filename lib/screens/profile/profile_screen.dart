import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/immersive_page.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/feedback_widgets.dart';
import '../../core/widgets/loading_overlay.dart';
import '../../core/widgets/profile_photo.dart';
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

  /// Opens a small menu to choose a new photo or remove the current one.
  Future<void> _changePhoto() async {
    final app = context.read<AppState>();
    final hasPhoto = app.profile.photoUrl != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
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
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                'Profile photo',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontSize: 19),
              ),
            ),
            ListTile(
              leading: const IconBadge(
                icon: Icons.photo_library_outlined,
                size: 40,
              ),
              title: Text(
                hasPhoto ? 'Choose a new photo' : 'Choose a photo',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text('JPG, PNG or WebP from your photos'),
              onTap: () => Navigator.of(ctx).pop('pick'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const IconBadge(
                  icon: Icons.delete_outline_rounded,
                  color: AppColors.danger,
                  size: 40,
                ),
                title: const Text(
                  'Remove photo',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;

    if (choice == 'remove') {
      await runBusy(
        'Removing photo…',
        app.removeProfilePhoto,
        successMessage: 'Profile photo removed',
      );
      return;
    }

    // Shrink on the device first: phone photos are often several MB, the backend
    // accepts up to 2 MB, and a profile photo never needs more than ~800 px.
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    if (!mounted || picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    final problem = Validators.profilePhoto(bytes);
    if (problem != null) {
      showError(context, AppException(problem));
      return;
    }
    final mimeType = Validators.photoMimeType(bytes)!;
    await runBusy(
      'Uploading photo…',
      () => app.uploadProfilePhoto(bytes: bytes, mimeType: mimeType),
      successMessage: 'Profile photo updated',
    );
  }

  /// Short summary of what a section holds, shown on its row.
  static String _preview(UserProfile p, ProfileSection section) {
    String orEmpty(String v) => v.trim().isEmpty ? _notAdded : v.trim();
    String list(List<String> v) => v.isEmpty ? _notAdded : v.join(', ');
    return switch (section) {
      ProfileSection.personal => orEmpty(p.fullName),
      ProfileSection.education => orEmpty(p.education),
      ProfileSection.skills => list(p.skills),
      ProfileSection.experience => orEmpty(p.experience),
      ProfileSection.interests => list(p.careerInterests),
      ProfileSection.roles => list(p.preferredJobRoles),
    };
  }

  static ProfileSection _nextToFill(UserProfile p) =>
      ProfileSection.values.firstWhere(
        (s) => _preview(p, s) == _notAdded,
        orElse: () => ProfileSection.personal,
      );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;

    if (!app.profileLoaded) {
      return Scaffold(
        body: Center(
          child: app.accountError != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorPanel(
                    error: app.accountError!,
                    onRetry: app.loadAccount,
                  ),
                )
              : const CircularProgressIndicator(),
        ),
      );
    }

    final children = <Widget>[
      SizedBox(
        height: 52,
        child: Center(
          child: Text(
            'Profile',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontSize: 18),
          ),
        ),
      ),
      _ProfileHero(
        profile: p,
        email: app.user?.email,
        onChangePhoto: busy ? null : _changePhoto,
      ),
      const SizedBox(height: 18),
      if (p.completeness < 1) ...[
        _CompletionCard(
          value: p.completeness,
          onTap: busy ? null : () => _edit(_nextToFill(p)),
        ),
        const SizedBox(height: 14),
      ],
      _RowGroup(
        children: [
          for (final section in ProfileSection.values)
            _ListRow(
              icon: section.icon,
              label: section.title,
              // The name is already shown large above, so that row needs no preview.
              value: section == ProfileSection.personal
                  ? null
                  : _preview(p, section),
              onTap: busy ? null : () => _edit(section),
            ),
        ],
      ),
      const SizedBox(height: 14),
      _RowGroup(
        children: [
          _ListRow(
            icon: Icons.logout_rounded,
            label: 'Log out',
            onTap: busy ? null : _logout,
          ),
          _ListRow(
            icon: Icons.delete_forever_outlined,
            label: 'Delete account and all data',
            danger: true,
            onTap: busy ? null : _deleteAccount,
          ),
        ],
      ),
    ];

    return LoadingOverlay(
      visible: busy,
      message: busyMessage,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -1.1),
              radius: 1.1,
              colors: [Colors.white, AppColors.background],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: app.loadAccount,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                itemCount: children.length,
                itemBuilder: (_, i) => Entrance(index: i, child: children[i]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _notAdded = 'Not added yet';

/// Round photo (or initial) with a camera button, then the name and email.
class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.profile,
    required this.email,
    required this.onChangePhoto,
  });

  final UserProfile profile;
  final String? email;
  final VoidCallback? onChangePhoto;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final name = profile.fullName.trim();
    return Column(
      children: [
        SizedBox(
          width: 108,
          height: 104,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              ProfilePhoto(url: profile.photoUrl, name: name, size: 96),
              Positioned(
                right: 0,
                bottom: 0,
                child: Tooltip(
                  message: 'Change profile photo',
                  child: Material(
                    color: AppColors.ink,
                    shape: const CircleBorder(
                      side: BorderSide(color: Colors.white, width: 3),
                    ),
                    child: InkWell(
                      onTap: onChangePhoto,
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.photo_camera_outlined,
                          size: 19,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          name.isEmpty ? 'Your profile' : name,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(
            fontSize: 22,
            letterSpacing: -0.4,
          ),
        ),
        if (email != null) ...[
          const SizedBox(height: 2),
          Text(
            email!,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// Highlight card that nudges the user to finish their profile.
class _CompletionCard extends StatelessWidget {
  const _CompletionCard({required this.value, required this.onTap});

  final double value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percent = (value * 100).round();
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          gradient: const LinearGradient(
            colors: [Colors.white, AppColors.primarySoft],
            stops: [0.4, 1],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.06),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: SizedBox(
            height: 84,
            child: Stack(
              children: [
                const Positioned(right: 0, bottom: 0, child: _ChecklistArt()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.track_changes_rounded,
                        color: AppColors.ink,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Complete your profile',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Flexible(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: value,
                                      minHeight: 6,
                                      color: AppColors.ink,
                                      backgroundColor: const Color(0xFFE9E3D2),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$percent%',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                    color: Color(0xFF6B4E00),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 112),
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

/// Small yellow checklist drawing on the completion card.
class _ChecklistArt extends StatelessWidget {
  const _ChecklistArt();

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double opacity) => Container(
      width: w,
      height: 6,
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: opacity),
        borderRadius: BorderRadius.circular(3),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        width: 120,
        height: 84,
        child: Stack(
          children: [
            Positioned(
              left: 46,
              top: 10,
              child: Container(
                width: 64,
                height: 58,
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    bar(38, 0.85),
                    const SizedBox(height: 6),
                    bar(28, 0.55),
                    const SizedBox(height: 6),
                    bar(33, 0.35),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 28,
              top: 44,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White rounded group of list rows with hairline dividers.
class _RowGroup extends StatelessWidget {
  const _RowGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 52),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One settings-style row: icon, label, optional preview and a round arrow.
class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? value;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.text;
    final empty = value == _notAdded;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          child: Row(
            children: [
              Icon(icon, size: 21, color: color),
              const SizedBox(width: 15),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: color,
                  ),
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 108),
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontStyle: empty ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: danger
                      ? AppColors.danger.withValues(alpha: 0.08)
                      : AppColors.background,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 17,
                  color: color,
                ),
              ),
            ],
          ),
        ),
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
