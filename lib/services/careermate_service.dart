import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../core/constants/supabase_config.dart';
import '../core/errors/app_exception.dart';
import '../models/compatibility_result.dart';
import '../models/history_record.dart';
import '../models/interview_models.dart';
import '../models/job_recommendation.dart';
import '../models/json_utils.dart';
import '../models/resume.dart';
import '../models/resume_analysis.dart';
import '../models/user_profile.dart';

/// CareerMateService (Class Diagram, Section 4.3). The presentation layer's client for
/// the CareerMate backend Edge Function: every request is an HTTPS POST carrying JSON
/// (Table 4.1) and the user's access token. The app never accesses the database,
/// storage or the external AI / Speech-to-Text services directly.
class CareerMateService {
  CareerMateService(this._functions);

  final sb.FunctionsClient _functions;

  /// Called when the backend rejects the request because the login is no longer
  /// valid (HTTP 401), so the app can sign out instead of showing errors forever.
  void Function()? onUnauthenticated;

  /// AI requests normally finish within 30 s (NFR02); allow extra time for slow networks.
  static const _aiTimeout = Duration(seconds: 70);
  static const _defaultTimeout = Duration(seconds: 30);

  Future<Object?> _call(
    String action, [
    Map<String, dynamic>? data,
    Duration timeout = _defaultTimeout,
  ]) async {
    try {
      final res = await _functions
          .invoke(
            SupabaseConfig.backendFunction,
            body: {'action': action, 'data': data ?? const {}},
          )
          .timeout(timeout);
      final body = res.data;
      return body is Map ? body['result'] : null;
    } catch (e) {
      final error = AppException.from(e);
      if (error.reason == 'unauthenticated') onUnauthenticated?.call();
      throw error;
    }
  }

  // ---- Account & profile (FR01, FR05, NFR09) ----

  Future<UserProfile> initialiseAccount({String fullName = ''}) async =>
      UserProfile.fromJson(
        asJsonMap(await _call('initialiseAccount', {'fullName': fullName})),
      );

  Future<UserProfile> updateProfile(UserProfile profile) async =>
      UserProfile.fromJson(
        asJsonMap(await _call('updateUserProfile', profile.toJson())),
      );

  Future<UserProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String mimeType,
  }) async => UserProfile.fromJson(
    asJsonMap(
      await _call('uploadProfilePhoto', {
        'contentBase64': base64Encode(bytes),
        'mimeType': mimeType,
      }, const Duration(seconds: 60)),
    ),
  );

  Future<UserProfile> removeProfilePhoto() async =>
      UserProfile.fromJson(asJsonMap(await _call('removeProfilePhoto')));

  Future<void> deleteAccount() async {
    await _call('deleteAccount', null, const Duration(seconds: 120));
  }

  // ---- Resumes (FR06 - FR11, FR24) ----

  Future<Resume> uploadResume({
    required String fileName,
    required Uint8List bytes,
  }) async => Resume.fromJson(
    asJsonMap(
      await _call('uploadResume', {
        'fileName': fileName,
        'contentBase64': base64Encode(bytes),
      }, const Duration(seconds: 70)),
    ),
  );

  Future<List<Resume>> listResumes() async =>
      asJsonList(await _call('listResumes')).map(Resume.fromJson).toList();

  Future<void> deleteResume(String resumeId) async {
    await _call('deleteResume', {'resumeId': resumeId});
  }

  Future<ResumeAnalysis> analyseResume(String resumeId) async =>
      ResumeAnalysis.fromJson(
        asJsonMap(
          await _call('analyseResume', {'resumeId': resumeId}, _aiTimeout),
        ),
      );

  // ---- Compatibility & recommendations (FR12 - FR16) ----

  Future<CompatibilityResult> assessCompatibility({
    required String resumeId,
    required String jobDescription,
  }) async => CompatibilityResult.fromJson(
    asJsonMap(
      await _call('assessCompatibility', {
        'resumeId': resumeId,
        'jobDescription': jobDescription,
      }, _aiTimeout),
    ),
  );

  Future<List<JobRecommendation>> generateRecommendations() async => asJsonList(
    await _call('generateRecommendations', null, _aiTimeout),
  ).map(JobRecommendation.fromJson).toList();

  // ---- Mock interview (FR17 - FR22) ----

  Future<({InterviewSession session, List<InterviewQuestion> questions})>
  startInterview(String jobRole) async {
    final json = asJsonMap(
      await _call('startInterview', {'jobRole': jobRole}, _aiTimeout),
    );
    final questions =
        asJsonList(json['questions']).map(InterviewQuestion.fromJson).toList()
          ..sort((a, b) => a.sequenceNumber.compareTo(b.sequenceNumber));
    return (
      session: InterviewSession.fromJson(asJsonMap(json['session'])),
      questions: questions,
    );
  }

  Future<String> transcribeAnswer({
    required Uint8List audio,
    required String mimeType,
  }) async {
    final json = asJsonMap(
      await _call('transcribeAnswer', {
        'audioBase64': base64Encode(audio),
        'mimeType': mimeType,
      }, _aiTimeout),
    );
    return asString(json['transcript']);
  }

  Future<({InterviewAnswer answer, InterviewFeedback feedback})> submitAnswer({
    required String sessionId,
    required String questionId,
    required String transcript,
  }) async {
    final json = asJsonMap(
      await _call('submitInterviewAnswer', {
        'sessionId': sessionId,
        'questionId': questionId,
        'transcript': transcript,
      }, _aiTimeout),
    );
    return (
      answer: InterviewAnswer.fromJson(asJsonMap(json['answer'])),
      feedback: InterviewFeedback.fromJson(asJsonMap(json['feedback'])),
    );
  }

  Future<InterviewSession> completeInterview(String sessionId) async =>
      InterviewSession.fromJson(
        asJsonMap(await _call('completeInterview', {'sessionId': sessionId})),
      );

  Future<void> cancelInterview(String sessionId) async {
    await _call('cancelInterview', {'sessionId': sessionId});
  }

  // ---- Result history (FR23, FR24) ----

  Future<List<HistoryRecord>> listHistory() async => asJsonList(
    await _call('listHistory'),
  ).map(HistoryRecord.fromJson).whereType<HistoryRecord>().toList();

  Future<Map<String, dynamic>> getHistoryRecord(
    HistoryType type,
    String id,
  ) async =>
      asJsonMap(await _call('getHistoryRecord', {'type': type.key, 'id': id}));

  Future<void> deleteHistoryRecord(HistoryType type, String id) async {
    await _call('deleteHistoryRecord', {'type': type.key, 'id': id});
  }
}
