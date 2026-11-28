import 'package:careermate/models/compatibility_result.dart';
import 'package:careermate/models/history_record.dart';
import 'package:careermate/models/interview_models.dart';
import 'package:careermate/models/job_recommendation.dart';
import 'package:careermate/models/json_utils.dart';
import 'package:careermate/models/resume_analysis.dart';
import 'package:careermate/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('callable results with Object? keys are converted to JSON maps', () {
    final Map<Object?, Object?> raw = {
      'resumeScore': 80,
      'strengths': ['a'],
    };
    final json = asJsonMap(raw);
    expect(json['resumeScore'], 80);
  });

  test('ResumeAnalysis parses data-dictionary fields', () {
    final a = ResumeAnalysis.fromJson({
      'analysisID': 'a1',
      'resumeID': 'r1',
      'fileName': 'cv.pdf',
      'resumeScore': 72.5,
      'strengths': ['Clear education section'],
      'weaknesses': ['Few metrics'],
      'suggestions': ['Quantify outcomes'],
      'createdAt': '2026-10-11T08:00:00.000Z',
    });
    expect(a.resumeScore, 72.5);
    expect(a.weaknesses, ['Few metrics']);
    expect(a.createdAt, isNotNull);
  });

  test('CompatibilityResult keeps matched requirements and skill gaps', () {
    final c = CompatibilityResult.fromJson({
      'compatibilityID': 'c1',
      'resumeID': 'r1',
      'jobDescription': 'JD',
      'compatibilityScore': 64,
      'matchedSkills': ['SQL'],
      'matchedRequirements': ['Degree in IT'],
      'skillGaps': ['Docker'],
      'suggestions': ['Learn Docker'],
    });
    expect(c.compatibilityScore, 64);
    expect(c.matchedRequirements, ['Degree in IT']);
    expect(c.skillGaps, ['Docker']);
  });

  test('match labels', () {
    expect(matchLabel(60, isTopResult: true), 'Best Match');
    expect(matchLabel(75, isTopResult: false), 'Strong Match');
    expect(matchLabel(55, isTopResult: false), 'Good Match');
  });

  test('profile sufficiency for recommendations', () {
    expect(
      const UserProfile(skills: ['SQL']).isSufficientForRecommendations,
      isFalse,
    );
    expect(
      const UserProfile(
        skills: ['SQL'],
        education: 'BSc',
      ).isSufficientForRecommendations,
      isTrue,
    );
  });

  test('HistoryRecord ignores unknown types', () {
    expect(HistoryRecord.fromJson({'type': 'unknown', 'id': 'x'}), isNull);
    final r = HistoryRecord.fromJson({
      'type': 'interview',
      'id': 's1',
      'title': 'Data Analyst',
      'subtitle': 'Mock interview · Completed',
      'score': 70,
      'status': 'Completed',
      'createdAt': '2026-10-11T08:00:00.000Z',
    })!;
    expect(r.type, HistoryType.interview);
    expect(r.score, 70);
  });

  group('interview session detail', () {
    final json = {
      'session': {
        'sessionID': 's1',
        'jobRole': 'Data Analyst',
        'status': 'Completed',
        'overallScore': 70,
        'startedAt': '2026-10-11T08:00:00.000Z',
        'completedAt': '2026-10-11T08:20:00.000Z',
      },
      'questions': [
        {
          'questionID': 'q2',
          'sessionID': 's1',
          'questionText': 'Second?',
          'sequenceNumber': 2,
        },
        {
          'questionID': 'q1',
          'sessionID': 's1',
          'questionText': 'First?',
          'sequenceNumber': 1,
        },
      ],
      'answers': [
        {'answerID': 'a1', 'questionID': 'q1', 'transcript': 'My answer'},
      ],
      'feedback': [
        {
          'feedbackID': 'f1',
          'answerID': 'a1',
          'answerScore': 70,
          'strengths': ['Clear'],
          'weaknesses': ['Short'],
          'suggestions': ['Use STAR'],
        },
      ],
    };

    test('links questions, answers and feedback in sequence order', () {
      final detail = InterviewSessionDetail.fromJson(json);
      expect(detail.items.map((i) => i.question.questionId), ['q1', 'q2']);
      expect(detail.items.first.answer?.transcript, 'My answer');
      expect(detail.items.first.feedback?.answerScore, 70);
      expect(detail.items.last.feedback, isNull);
      expect(detail.session.isCompleted, isTrue);
    });

    test(
      'summary favours strengths of high scores and weaknesses of low scores',
      () {
        const high = InterviewFeedback(
          feedbackId: 'f1',
          answerId: 'a1',
          answerScore: 90,
          strengths: ['Great structure'],
          weaknesses: ['Minor filler words'],
          suggestions: ['Keep it up'],
        );
        const low = InterviewFeedback(
          feedbackId: 'f2',
          answerId: 'a2',
          answerScore: 40,
          strengths: ['Polite'],
          weaknesses: ['No example given'],
          suggestions: ['Add a concrete example'],
        );
        final summary = InterviewSummary.fromFeedback([low, high]);
        expect(summary.strongestAreas.first, 'Great structure');
        expect(summary.improvementAreas.first, 'No example given');
        expect(summary.practiceFocus.first, 'Add a concrete example');
      },
    );
  });
}
