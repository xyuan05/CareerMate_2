import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/errors/app_exception.dart';
import '../models/app_user.dart';
import '../models/compatibility_result.dart';
import '../models/history_record.dart';
import '../models/job_recommendation.dart';
import '../models/resume.dart';
import '../models/resume_analysis.dart';
import '../models/user_profile.dart';
import '../services/authentication_service.dart';
import '../services/careermate_service.dart';

/// Application state shared by the screens. Data is always loaded from and saved
/// through the backend; nothing is persisted on the device.
class AppState extends ChangeNotifier {
  AppState({
    required AuthenticationService auth,
    required CareerMateService backend,
  }) : _auth = auth,
       _backend = backend {
    _authSub = _auth.authEvents().listen(_onAuthEvent);
    _backend.onUnauthenticated = _onSessionExpired;
  }

  bool _recovering = false;
  DateTime? _lastRecovery;

  /// The backend rejected the login (HTTP 401). Usually the access token has just
  /// expired, so renew it and reload; if it cannot be renewed (or was renewed a
  /// moment ago and is still rejected), sign out so the router shows the login screen.
  Future<void> _onSessionExpired() async {
    if (_recovering || user == null) return;
    _recovering = true;
    try {
      final now = DateTime.now();
      final recentlyRenewed =
          _lastRecovery != null &&
          now.difference(_lastRecovery!) < const Duration(seconds: 30);
      if (!recentlyRenewed && await _auth.refreshSession()) {
        _lastRecovery = now;
        unawaited(loadAccount());
        return;
      }
      await _auth.logout();
    } catch (_) {
      // Signing out locally can still fail offline; the next auth event resolves it.
    } finally {
      _recovering = false;
    }
  }

  final AuthenticationService _auth;
  final CareerMateService _backend;
  late final StreamSubscription<AuthEvent> _authSub;

  /// Changes only when sign-in state changes (signed in or out, password recovery).
  /// The router listens to this rather than to every data change, so saving or
  /// deleting data never re-runs navigation and undoes a pending pop.
  final authChanges = ValueNotifier<int>(0);

  bool authResolved = false;
  AppUser? user;
  bool get isLoggedIn => user != null;

  /// True after the user opened a password-reset link; the router then shows the
  /// Set New Password screen until a new password is saved (FR03).
  bool passwordRecovery = false;

  UserProfile profile = const UserProfile();
  bool profileLoaded = false;
  AppException? accountError;

  List<Resume> resumes = [];
  bool resumesLoaded = false;

  List<HistoryRecord> history = [];
  bool historyLoaded = false;
  bool historyLoading = false;
  AppException? historyError;

  ResumeAnalysis? latestAnalysis;
  CompatibilityResult? latestCompatibility;
  List<JobRecommendation>? latestRecommendations;

  Future<void> _onAuthEvent(AuthEvent event) async {
    if (event.kind == AuthEventKind.passwordRecovery) passwordRecovery = true;
    if (event.kind == AuthEventKind.signedOut) passwordRecovery = false;
    final next = event.user;
    final changed = next?.userId != user?.userId;
    user = next;
    authResolved = true;
    if (changed) _clearUserData();
    notifyListeners();
    authChanges.value++;
    if (next != null && changed) {
      // A restored session can carry an expired token; renew it before loading.
      if (event.sessionExpired && !await _auth.refreshSession()) {
        await _auth.logout();
        return;
      }
      await loadAccount();
    }
  }

  void _clearUserData() {
    profile = const UserProfile();
    profileLoaded = false;
    accountError = null;
    resumes = [];
    resumesLoaded = false;
    history = [];
    historyLoaded = false;
    historyError = null;
    latestAnalysis = null;
    latestCompatibility = null;
    latestRecommendations = null;
  }

  /// Creates the USER / USER_PROFILE records if needed and loads the user's data.
  Future<void> loadAccount() async {
    accountError = null;
    notifyListeners();
    try {
      profile = await _backend.initialiseAccount(
        fullName: _auth.pendingFullName ?? '',
      );
      profileLoaded = true;
      notifyListeners();
      await Future.wait([refreshResumes(), refreshHistory()]);
    } catch (e) {
      accountError = AppException.from(e);
      notifyListeners();
    }
  }

  // ---- Account access (FR01 - FR04) ----

  /// Signs the new user in straight away (no email confirmation).
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) => _auth.register(email: email, password: password, fullName: fullName);

  Future<void> login({required String email, required String password}) =>
      _auth.login(email: email, password: password);

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordReset(email);

  Future<void> setNewPassword(String password) async {
    await _auth.updatePassword(password);
    passwordRecovery = false;
    notifyListeners();
    authChanges.value++;
  }

  Future<void> logout() => _auth.logout();

  /// NFR09: deletes all stored data and the account itself.
  Future<void> deleteAccount() async {
    await _backend.deleteAccount();
    try {
      await _auth.logout();
    } catch (_) {
      // The account no longer exists; the local session is cleared anyway.
    }
  }

  // ---- Profile (FR05) ----

  Future<void> saveProfile(UserProfile next) async {
    profile = await _backend.updateProfile(next);
    notifyListeners();
  }

  Future<void> uploadProfilePhoto({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    profile = await _backend.uploadProfilePhoto(
      bytes: bytes,
      mimeType: mimeType,
    );
    notifyListeners();
  }

  Future<void> removeProfilePhoto() async {
    profile = await _backend.removeProfilePhoto();
    notifyListeners();
  }

  // ---- Resumes (FR06 - FR11, FR24) ----

  Future<void> refreshResumes() async {
    resumes = await _backend.listResumes();
    resumesLoaded = true;
    notifyListeners();
  }

  Future<Resume> uploadResume({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final resume = await _backend.uploadResume(
      fileName: fileName,
      bytes: bytes,
    );
    resumes = [resume, ...resumes.where((r) => r.resumeId != resume.resumeId)];
    notifyListeners();
    return resume;
  }

  Future<void> deleteResume(String resumeId) async {
    await _backend.deleteResume(resumeId);
    resumes = resumes.where((r) => r.resumeId != resumeId).toList();
    if (latestAnalysis?.resumeId == resumeId) latestAnalysis = null;
    if (latestCompatibility?.resumeId == resumeId) latestCompatibility = null;
    notifyListeners();
    unawaited(refreshHistory());
  }

  Future<ResumeAnalysis> analyseResume(String resumeId) async {
    final result = await _backend.analyseResume(resumeId);
    latestAnalysis = result;
    notifyListeners();
    unawaited(refreshHistory());
    return result;
  }

  // ---- Compatibility & recommendations (FR12 - FR16) ----

  Future<CompatibilityResult> assessCompatibility({
    required String resumeId,
    required String jobDescription,
  }) async {
    final result = await _backend.assessCompatibility(
      resumeId: resumeId,
      jobDescription: jobDescription,
    );
    latestCompatibility = result;
    notifyListeners();
    unawaited(refreshHistory());
    return result;
  }

  Future<List<JobRecommendation>> generateRecommendations() async {
    final result = await _backend.generateRecommendations();
    latestRecommendations = result;
    notifyListeners();
    unawaited(refreshHistory());
    return result;
  }

  // ---- Result history (FR23, FR24) ----

  Future<void> refreshHistory() async {
    historyLoading = true;
    historyError = null;
    notifyListeners();
    try {
      history = await _backend.listHistory();
      historyLoaded = true;
    } catch (e) {
      historyError = AppException.from(e);
    } finally {
      historyLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteHistoryRecord(HistoryType type, String id) async {
    await _backend.deleteHistoryRecord(type, id);
    history = history.where((h) => !(h.type == type && h.id == id)).toList();
    if (type == HistoryType.resumeAnalysis &&
        latestAnalysis?.analysisId == id) {
      latestAnalysis = null;
    }
    if (type == HistoryType.compatibility &&
        latestCompatibility?.compatibilityId == id) {
      latestCompatibility = null;
    }
    if (type == HistoryType.recommendation) {
      latestRecommendations = latestRecommendations
          ?.where((r) => r.recommendationId != id)
          .toList();
    }
    notifyListeners();
  }

  HistoryRecord? latestOf(HistoryType type) {
    for (final h in history) {
      if (h.type == type) return h;
    }
    return null;
  }

  @override
  void dispose() {
    _authSub.cancel();
    authChanges.dispose();
    super.dispose();
  }
}
