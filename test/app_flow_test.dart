// End-to-end UI tests of the main user flows. They drive the real router and screens,
// with in-memory stand-ins for Supabase Auth and the backend Edge Function, so they
// need no network and use no AI credits.
import 'dart:async';
import 'dart:typed_data';

import 'package:careermate/app.dart';
import 'package:careermate/core/errors/app_exception.dart';
import 'package:careermate/models/app_user.dart';
import 'package:careermate/models/compatibility_result.dart';
import 'package:careermate/models/history_record.dart';
import 'package:careermate/models/interview_models.dart';
import 'package:careermate/models/job_recommendation.dart';
import 'package:careermate/models/resume.dart';
import 'package:careermate/models/resume_analysis.dart';
import 'package:careermate/models/user_profile.dart';
import 'package:careermate/providers/app_state.dart';
import 'package:careermate/services/authentication_service.dart';
import 'package:careermate/services/careermate_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

// ---------------------------------------------------------------------------
// Fakes

class FakeAuth extends AuthenticationService {
  FakeAuth()
    : super(
        sb.GoTrueClient(url: 'http://127.0.0.1:9', autoRefreshToken: false),
      );

  final _events = StreamController<AuthEvent>.broadcast();
  AppUser? _user;
  String? lastPassword;

  static const user = AppUser(userId: 'u1', email: 'alex@example.com');

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AuthEvent> authEvents() => _events.stream;

  @override
  String? get pendingFullName => null;

  /// Whether renewing an expired login succeeds.
  bool canRefresh = false;

  @override
  Future<bool> refreshSession() async => canRefresh;

  /// Simulates Supabase reporting the restored session at start-up.
  void emitInitial({required bool signedIn}) {
    _user = signedIn ? user : null;
    _events.add(
      AuthEvent(signedIn ? AuthEventKind.signedIn : AuthEventKind.other, _user),
    );
  }

  @override
  Future<void> login({required String email, required String password}) async {
    lastPassword = password;
    _user = AppUser(userId: 'u1', email: email);
    _events.add(AuthEvent(AuthEventKind.signedIn, _user));
  }

  @override
  Future<void> register({
    required String email,
    required String password,
    required String fullName,
  }) => login(email: email, password: password);

  @override
  Future<void> logout() async {
    _user = null;
    _events.add(const AuthEvent(AuthEventKind.signedOut, null));
  }
}

class FakeBackend extends CareerMateService {
  FakeBackend() : super(sb.FunctionsClient('http://127.0.0.1:9', {}));

  final calls = <String>[];
  UserProfile profile = const UserProfile(
    fullName: 'Alex Tan',
    education: 'BSc Software Engineering',
    skills: ['Flutter', 'Python'],
  );
  final resumes = <Resume>[
    Resume(
      resumeId: 'r1',
      fileName: 'Alex_Resume.pdf',
      uploadedAt: DateTime(2026, 11, 1),
      wordCount: 420,
    ),
  ];
  final history = <HistoryRecord>[];
  bool accountDeleted = false;

  final _now = DateTime(2026, 11, 17, 10);

  void _record(HistoryType type, String id, String title, double? score) {
    history.insert(
      0,
      HistoryRecord(
        type: type,
        id: id,
        title: title,
        subtitle: '',
        score: score,
        status: null,
        createdAt: _now,
      ),
    );
  }

  /// When true, every call fails as an expired login (HTTP 401).
  bool sessionExpired = false;

  @override
  Future<UserProfile> initialiseAccount({String fullName = ''}) async {
    calls.add('initialiseAccount');
    if (sessionExpired) {
      sessionExpired = false; // the next call uses the renewed token
      onUnauthenticated?.call();
      throw const AppException(
        'Your session has expired. Please sign in again.',
        reason: 'unauthenticated',
      );
    }
    return profile;
  }

  @override
  Future<UserProfile> updateProfile(UserProfile p) async {
    calls.add('updateUserProfile');
    if (p.fullName.trim().isEmpty) throw Exception('Full name is required');
    return profile = p;
  }

  @override
  Future<UserProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    calls.add('uploadProfilePhoto:$mimeType');
    return profile = profile.copyWith().withPhoto(
      'https://example.test/photo.jpg',
    );
  }

  @override
  Future<UserProfile> removeProfilePhoto() async {
    calls.add('removeProfilePhoto');
    return profile = profile.copyWith().withPhoto(null);
  }

  @override
  Future<void> deleteAccount() async {
    calls.add('deleteAccount');
    accountDeleted = true;
  }

  @override
  Future<List<Resume>> listResumes() async => List.of(resumes);

  @override
  Future<Resume> uploadResume({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final r = Resume(
      resumeId: 'r${resumes.length + 1}',
      fileName: fileName,
      uploadedAt: _now,
      wordCount: 100,
    );
    resumes.insert(0, r);
    return r;
  }

  @override
  Future<void> deleteResume(String resumeId) async {
    calls.add('deleteResume');
    resumes.removeWhere((r) => r.resumeId == resumeId);
  }

  @override
  Future<ResumeAnalysis> analyseResume(String resumeId) async {
    calls.add('analyseResume');
    _record(HistoryType.resumeAnalysis, 'a1', 'Alex_Resume.pdf', 81);
    return ResumeAnalysis(
      analysisId: 'a1',
      resumeId: resumeId,
      fileName: 'Alex_Resume.pdf',
      resumeScore: 81,
      strengths: const ['Clear project descriptions'],
      weaknesses: const ['Few measurable achievements'],
      suggestions: const ['Quantify your results'],
      createdAt: _now,
    );
  }

  @override
  Future<CompatibilityResult> assessCompatibility({
    required String resumeId,
    required String jobDescription,
  }) async {
    calls.add('assessCompatibility');
    _record(HistoryType.compatibility, 'c1', 'Junior Flutter Developer', 67);
    return CompatibilityResult(
      compatibilityId: 'c1',
      resumeId: resumeId,
      fileName: 'Alex_Resume.pdf',
      jobDescription: jobDescription,
      compatibilityScore: 67,
      matchedSkills: const ['Flutter'],
      matchedRequirements: const ['Degree in Computing'],
      skillGaps: const ['Kotlin'],
      suggestions: const ['Mention your Git experience'],
      createdAt: _now,
    );
  }

  @override
  Future<List<JobRecommendation>> generateRecommendations() async {
    calls.add('generateRecommendations');
    _record(HistoryType.recommendation, 'j1', 'Mobile Developer', 90);
    return [
      for (final (i, role) in ['Mobile Developer', 'Software Engineer'].indexed)
        JobRecommendation(
          recommendationId: 'j${i + 1}',
          jobRole: role,
          reason: 'Your Flutter projects match this role.',
          matchScore: 90.0 - i * 15,
          matchingSkills: const ['Flutter'],
          improvementAreas: const ['Testing'],
          nextSteps: const ['Publish an app'],
          createdAt: _now,
        ),
    ];
  }

  @override
  Future<({InterviewSession session, List<InterviewQuestion> questions})>
  startInterview(String jobRole) async {
    calls.add('startInterview:$jobRole');
    return (
      session: InterviewSession(
        sessionId: 's1',
        jobRole: jobRole,
        status: InterviewSession.statusInProgress,
        overallScore: null,
        startedAt: _now,
        completedAt: null,
      ),
      questions: [
        for (var i = 1; i <= 5; i++)
          InterviewQuestion(
            questionId: 'q$i',
            questionText: 'Interview question number $i?',
            sequenceNumber: i,
          ),
      ],
    );
  }

  @override
  Future<void> cancelInterview(String sessionId) async =>
      calls.add('cancelInterview');

  @override
  Future<List<HistoryRecord>> listHistory() async => List.of(history);

  @override
  Future<Map<String, dynamic>> getHistoryRecord(
    HistoryType type,
    String id,
  ) async {
    calls.add('getHistoryRecord:${type.key}');
    return {
      'analysisID': id,
      'resumeID': 'r1',
      'fileName': 'Alex_Resume.pdf',
      'resumeScore': 81,
      'strengths': ['Clear project descriptions'],
      'weaknesses': ['Few measurable achievements'],
      'suggestions': ['Quantify your results'],
      'createdAt': _now.toIso8601String(),
    };
  }

  @override
  Future<void> deleteHistoryRecord(HistoryType type, String id) async {
    calls.add('deleteHistoryRecord');
    history.removeWhere((h) => h.type == type && h.id == id);
  }
}

// ---------------------------------------------------------------------------
// Helpers

late FakeAuth auth;
late FakeBackend backend;

Future<void> startApp(
  WidgetTester tester, {
  bool signedIn = true,
  bool sessionExpired = false,
  bool canRefresh = false,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  auth = FakeAuth()..canRefresh = canRefresh;
  backend = FakeBackend()..sessionExpired = sessionExpired;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<CareerMateService>.value(value: backend),
        ChangeNotifierProvider(
          create: (_) => AppState(auth: auth, backend: backend),
        ),
      ],
      child: const CareerMateApp(),
    ),
  );
  auth.emitInitial(signedIn: signedIn);
  await settle(tester);
}

/// Like pumpAndSettle, but tolerant of endless spinners.
Future<void> settle(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Scrolls the visible list until [text] is built and on screen. Lists build lazily.
Future<void> scrollTo(WidgetTester tester, String text) async {
  for (var i = 0; i < 30 && find.text(text).evaluate().isEmpty; i++) {
    await tester.drag(
      find.byType(Scrollable).hitTestable().first,
      const Offset(0, -250),
    );
    await tester.pump();
  }
  if (find.text(text).evaluate().isNotEmpty) {
    await tester.ensureVisible(find.text(text).first);
    await tester.pump();
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  if (find.text(text).hitTestable().evaluate().isEmpty) {
    await scrollTo(tester, text);
  }
  await tester.tap(find.text(text).hitTestable().first);
  await settle(tester);
}

/// Scrolls the current list (if needed) and checks the text is on screen.
Future<void> expectShown(WidgetTester tester, String text) async {
  if (find.text(text).hitTestable().evaluate().isEmpty) {
    await scrollTo(tester, text);
  }
  expect(find.text(text).hitTestable(), findsWidgets, reason: text);
}

Future<void> tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).last);
  await settle(tester);
}

// ---------------------------------------------------------------------------

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('login validates input and opens the dashboard (FR02)', (
    tester,
  ) async {
    await startApp(tester, signedIn: false);
    expect(find.text('Welcome back'), findsOneWidget);

    await tapText(tester, 'Log In');
    expect(
      find.text('Welcome back'),
      findsOneWidget,
      reason: 'empty form must not submit',
    );
    expect(auth.lastPassword, isNull);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Secret123');
    await tapText(tester, 'Log In');

    expect(find.text('Hello, Alex!'), findsOneWidget);
    expect(backend.calls, contains('initialiseAccount'));
  });

  testWidgets('dashboard links open every main feature', (tester) async {
    await startApp(tester);
    final screens = {
      'Resume Analysis': 'My resumes',
      'Resume–Job Compatibility': 'Analyse Compatibility',
      'Job-Role Recommendations': 'Get Recommendations',
      'Mock Interview': 'Start Interview',
      'Result History': 'All',
    };
    for (final entry in screens.entries) {
      await tapTab(tester, 'Home');
      await tapText(tester, entry.key);
      await expectShown(tester, entry.value);
    }
  });

  testWidgets('profile sections can be edited and saved (FR05)', (
    tester,
  ) async {
    await startApp(tester);
    await tapTab(tester, 'Profile');
    expect(find.text('Alex Tan'), findsWidgets);

    await tapText(tester, 'Personal information');
    await tester.enterText(find.byType(TextFormField).last, '');
    await tapText(tester, 'Save Changes');
    expect(find.text('Full name is required'), findsOneWidget);
    expect(backend.calls, isNot(contains('updateUserProfile')));

    await tester.enterText(find.byType(TextFormField).last, 'Alexandra Tan');
    await tapText(tester, 'Save Changes');
    expect(backend.profile.fullName, 'Alexandra Tan');
    expect(find.text('Alexandra Tan'), findsWidgets);

    await tapText(tester, 'Experience'); // row opens its editor
    await tester.enterText(find.byType(TextFormField).last, 'Intern at Acme');
    await tapText(tester, 'Save Changes');
    expect(backend.profile.experience, 'Intern at Acme');
    await expectShown(tester, 'Intern at Acme');

    // Skills: tap a suggestion chip, then save.
    await tapText(tester, 'Skills');
    await tapText(tester, '+ SQL');
    await tapText(tester, 'Save Changes');
    expect(backend.profile.skills, ['Flutter', 'Python', 'SQL']);
  });

  testWidgets(
    'resume analysis shows the score and is saved to history (FR09 - FR11)',
    (tester) async {
      await startApp(tester);
      await tapTab(tester, 'Resume');
      expect(find.text('Alex_Resume.pdf'), findsOneWidget);

      await tapText(tester, 'Analyse');
      expect(backend.calls, contains('analyseResume'));
      expect(find.text('Resume analysis completed and saved'), findsOneWidget);
      await expectShown(tester, 'Strengths');
      await expectShown(tester, 'Clear project descriptions');

      await tapTab(tester, 'History');
      expect(find.text('Alex_Resume.pdf'), findsOneWidget);
    },
  );

  testWidgets(
    'compatibility validates the job description and shows gaps (FR12 - FR15)',
    (tester) async {
      await startApp(tester);
      await tapTab(tester, 'AI Tools');
      await tapText(tester, 'Resume–Job Compatibility');

      await tester.enterText(find.byType(TextFormField).last, 'Too short');
      await tapText(tester, 'Analyse Compatibility');
      expect(backend.calls, isNot(contains('assessCompatibility')));

      await tester.enterText(
        find.byType(TextFormField).last,
        'Junior Flutter Developer. Build mobile apps with Flutter and Dart, work with REST '
        'APIs and Git. Degree in Computing required. Kotlin is a plus.',
      );
      await tapText(tester, 'Analyse Compatibility');
      expect(backend.calls, contains('assessCompatibility'));
      await expectShown(tester, 'Skill gaps');
      await expectShown(tester, 'Kotlin');
    },
  );

  testWidgets('recommendations list roles and open role details (FR16)', (
    tester,
  ) async {
    await startApp(tester);
    await tapTab(tester, 'AI Tools');
    await tapText(tester, 'Job-Role Recommendations');
    await tapText(tester, 'Get Recommendations');

    expect(find.text('Mobile Developer'), findsOneWidget);
    expect(find.textContaining('Best Match'), findsOneWidget);

    await tapText(tester, 'Mobile Developer');
    expect(find.text('Why this role suits you'), findsOneWidget);
    await tapText(tester, 'Practise Interview for This Role');
    await expectShown(tester, 'Start Interview');
    await tapText(tester, 'Start Interview');
    expect(backend.calls, contains('startInterview:Mobile Developer'));
  });

  testWidgets('mock interview starts with the chosen role (FR17, FR18)', (
    tester,
  ) async {
    await startApp(tester);
    await tapTab(tester, 'AI Tools');
    await tapText(tester, 'Mock Interview');
    await tapText(tester, 'Start Interview');

    expect(backend.calls, contains('startInterview:Software Engineer'));
    expect(find.text('Question 1 of 5'), findsOneWidget);
    expect(find.text('Interview question number 1?'), findsOneWidget);
    expect(find.text('Tap to start recording your answer'), findsOneWidget);
  });

  testWidgets(
    'history opens a result and deletes it after confirmation (FR23, FR24)',
    (tester) async {
      await startApp(tester);
      await tapTab(tester, 'Resume');
      await tapText(tester, 'Analyse');
      await tapTab(tester, 'History');

      await tapText(tester, 'Alex_Resume.pdf');
      expect(backend.calls, contains('getHistoryRecord:resumeAnalysis'));
      await expectShown(tester, 'Strengths');

      await tester.tap(find.byTooltip('Delete result'));
      await settle(tester);
      await tapText(tester, 'Cancel');
      expect(backend.calls, isNot(contains('deleteHistoryRecord')));

      await tester.tap(find.byTooltip('Delete result'));
      await settle(tester);
      await tapText(tester, 'Delete');
      expect(backend.calls, contains('deleteHistoryRecord'));
      expect(
        find.text('You have not completed any analysis or interview yet.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('log out returns to the login screen (FR04)', (tester) async {
    await startApp(tester);
    await tapTab(tester, 'Profile');
    await tapText(tester, 'Log out');
    await tapText(tester, 'Log out'); // confirm dialog
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('delete account asks first, then removes the account (NFR09)', (
    tester,
  ) async {
    await startApp(tester);
    await tapTab(tester, 'Profile');
    await tapText(tester, 'Delete account and all data');
    await tapText(tester, 'Delete account');
    expect(backend.accountDeleted, isTrue);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('an expired token is renewed and the dashboard reloads', (
    tester,
  ) async {
    await startApp(tester, sessionExpired: true, canRefresh: true);
    expect(find.text('Hello, Alex!'), findsOneWidget);
    expect(backend.calls.where((c) => c == 'initialiseAccount').length, 2);
  });

  testWidgets('an expired login returns to the login screen', (tester) async {
    await startApp(tester, sessionExpired: true);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(auth.currentUser, isNull);
  });

  testWidgets('a profile photo can be removed from the profile (photo)', (
    tester,
  ) async {
    await startApp(tester);
    backend.profile = backend.profile.withPhoto('https://example.test/p.jpg');
    final app = tester.element(find.byType(Scaffold).first).read<AppState>();
    await app.loadAccount();
    await settle(tester);
    await tapTab(tester, 'Profile');

    await tester.tap(find.byTooltip('Change profile photo'));
    await settle(tester);
    expect(find.text('Choose a new photo'), findsOneWidget);
    await tapText(tester, 'Remove photo');
    expect(backend.calls, contains('removeProfilePhoto'));
    expect(app.profile.photoUrl, isNull);
    expect(find.text('Profile photo removed'), findsOneWidget);
  });

  testWidgets('uploading a photo updates the profile (photo)', (tester) async {
    await startApp(tester);
    final app = tester.element(find.byType(Scaffold).first).read<AppState>();
    await app.uploadProfilePhoto(
      bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 1]),
      mimeType: 'image/jpeg',
    );
    expect(backend.calls, contains('uploadProfilePhoto:image/jpeg'));
    expect(app.profile.photoUrl, 'https://example.test/photo.jpg');
  });
}

extension on UserProfile {
  UserProfile withPhoto(String? url) => UserProfile(
    fullName: fullName,
    education: education,
    skills: skills,
    experience: experience,
    careerInterests: careerInterests,
    preferredJobRoles: preferredJobRoles,
    photoUrl: url,
  );
}
