import 'json_utils.dart';

/// INTERVIEW_SESSION (Table 4.8).
class InterviewSession {
  const InterviewSession({
    required this.sessionId,
    required this.jobRole,
    required this.status,
    required this.overallScore,
    required this.startedAt,
    required this.completedAt,
  });

  static const statusInProgress = 'In Progress';
  static const statusCompleted = 'Completed';
  static const statusCancelled = 'Cancelled';

  final String sessionId;
  final String jobRole;
  final String status;
  final double? overallScore;
  final DateTime? startedAt;
  final DateTime? completedAt;

  bool get isCompleted => status == statusCompleted;

  factory InterviewSession.fromJson(Map<String, dynamic> json) =>
      InterviewSession(
        sessionId: asString(json['sessionID']),
        jobRole: asString(json['jobRole']),
        status: asString(json['status'], statusInProgress),
        overallScore: asNullableDouble(json['overallScore']),
        startedAt: asDate(json['startedAt']),
        completedAt: asDate(json['completedAt']),
      );
}

/// INTERVIEW_QUESTION (Table 4.9).
class InterviewQuestion {
  const InterviewQuestion({
    required this.questionId,
    required this.questionText,
    required this.sequenceNumber,
  });

  final String questionId;
  final String questionText;
  final int sequenceNumber;

  factory InterviewQuestion.fromJson(Map<String, dynamic> json) =>
      InterviewQuestion(
        questionId: asString(json['questionID']),
        questionText: asString(json['questionText']),
        sequenceNumber: (json['sequenceNumber'] as num?)?.toInt() ?? 0,
      );
}

/// INTERVIEW_ANSWER (Table 4.10).
class InterviewAnswer {
  const InterviewAnswer({
    required this.answerId,
    required this.questionId,
    required this.transcript,
    required this.submittedAt,
  });

  final String answerId;
  final String questionId;
  final String transcript;
  final DateTime? submittedAt;

  factory InterviewAnswer.fromJson(Map<String, dynamic> json) =>
      InterviewAnswer(
        answerId: asString(json['answerID']),
        questionId: asString(json['questionID']),
        transcript: asString(json['transcript']),
        submittedAt: asDate(json['submittedAt']),
      );
}

/// INTERVIEW_FEEDBACK (Table 4.11).
class InterviewFeedback {
  const InterviewFeedback({
    required this.feedbackId,
    required this.answerId,
    required this.answerScore,
    required this.strengths,
    required this.weaknesses,
    required this.suggestions,
  });

  final String feedbackId;
  final String answerId;
  final double answerScore;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> suggestions;

  factory InterviewFeedback.fromJson(Map<String, dynamic> json) =>
      InterviewFeedback(
        feedbackId: asString(json['feedbackID']),
        answerId: asString(json['answerID']),
        answerScore: asDouble(json['answerScore']),
        strengths: asStringList(json['strengths']),
        weaknesses: asStringList(json['weaknesses']),
        suggestions: asStringList(json['suggestions']),
      );
}

/// One question with its answer and feedback, as shown in result screens.
class AnsweredQuestion {
  const AnsweredQuestion({required this.question, this.answer, this.feedback});

  final InterviewQuestion question;
  final InterviewAnswer? answer;
  final InterviewFeedback? feedback;
}

/// A session together with all of its questions, answers and feedback.
class InterviewSessionDetail {
  const InterviewSessionDetail({required this.session, required this.items});

  final InterviewSession session;
  final List<AnsweredQuestion> items;

  List<InterviewFeedback> get feedback =>
      items.map((e) => e.feedback).whereType<InterviewFeedback>().toList();

  factory InterviewSessionDetail.fromJson(Map<String, dynamic> json) {
    final questions =
        asJsonList(json['questions']).map(InterviewQuestion.fromJson).toList()
          ..sort((a, b) => a.sequenceNumber.compareTo(b.sequenceNumber));
    final answers = {
      for (final a in asJsonList(json['answers']).map(InterviewAnswer.fromJson))
        a.questionId: a,
    };
    final feedback = {
      for (final f in asJsonList(
        json['feedback'],
      ).map(InterviewFeedback.fromJson))
        f.answerId: f,
    };
    return InterviewSessionDetail(
      session: InterviewSession.fromJson(asJsonMap(json['session'])),
      items: [
        for (final q in questions)
          AnsweredQuestion(
            question: q,
            answer: answers[q.questionId],
            feedback: answers[q.questionId] == null
                ? null
                : feedback[answers[q.questionId]!.answerId],
          ),
      ],
    );
  }
}

/// Overall-result summary (Section 4.8.6 d), derived from the stored answer feedback.
class InterviewSummary {
  const InterviewSummary({
    required this.strongestAreas,
    required this.improvementAreas,
    required this.practiceFocus,
  });

  final List<String> strongestAreas;
  final List<String> improvementAreas;
  final List<String> practiceFocus;

  factory InterviewSummary.fromFeedback(List<InterviewFeedback> feedback) {
    List<String> collect(Iterable<List<String>> lists, int max) {
      final seen = <String>{};
      final result = <String>[];
      for (final list in lists) {
        for (final item in list) {
          if (seen.add(item.toLowerCase())) result.add(item);
          if (result.length >= max) return result;
        }
      }
      return result;
    }

    final byScoreDesc = [...feedback]
      ..sort((a, b) => b.answerScore.compareTo(a.answerScore));
    final byScoreAsc = byScoreDesc.reversed.toList();
    return InterviewSummary(
      strongestAreas: collect(byScoreDesc.map((f) => f.strengths), 4),
      improvementAreas: collect(byScoreAsc.map((f) => f.weaknesses), 4),
      practiceFocus: collect(byScoreAsc.map((f) => f.suggestions), 3),
    );
  }
}
