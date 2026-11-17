import * as ai from "../../_shared/aiService.ts";
import { LIMITS, SESSION_STATUS } from "../../_shared/config.ts";
import {
  db,
  DbError,
  getOwnedSession,
  getProfile,
  loadSessionDetail,
  must,
  type QuestionRow,
  serialiseAnswer,
  serialiseFeedback,
  serialiseQuestion,
  serialiseSession,
  type SessionRow,
} from "../../_shared/db.ts";
import { invalidInput, notFound, precondition } from "../../_shared/errors.ts";
import { transcribe } from "../../_shared/speechToTextService.ts";
import { requireId, requireString, validateAudio, validateJobRole } from "../../_shared/validation.ts";
import type { Handler } from "../types.ts";

/** FR17 - FR18: validates the role, generates questions and creates the session (Section 4.9.4). */
export const startInterview: Handler = async ({ uid }, data) => {
  const jobRole = validateJobRole(data.jobRole);
  const profile = await getProfile(uid);
  const questions = await ai.generateInterviewQuestions(
    jobRole,
    profile && {
      education: profile.education,
      skills: profile.skills,
      experience: profile.experience,
      careerInterests: profile.career_interests,
      preferredJobRoles: profile.preferred_job_roles,
    },
  );

  // Session and questions are created together in one database transaction.
  const sessionId = must(
    await db().rpc("create_interview_session", { p_user_id: uid, p_job_role: jobRole, p_questions: questions }),
  ) as string;
  const session = must(
    await db().from("interview_sessions").select("*").eq("session_id", sessionId).single(),
  ) as SessionRow;
  const questionRows = must(
    await db().from("interview_questions").select("*").eq("session_id", sessionId).order("sequence_number"),
  ) as QuestionRow[];
  return { session: serialiseSession(session), questions: questionRows.map(serialiseQuestion) };
};

/** FR20: converts the recorded answer to text. The audio itself is not stored. */
export const transcribeAnswer: Handler = async (_caller, data) => {
  const audio = validateAudio(data.audioBase64, data.mimeType);
  const transcript = await transcribe(audio);
  if (transcript.split(/\s+/).filter(Boolean).length < 3) {
    throw precondition(
      "CareerMate could not hear a clear answer. Please record your answer again.",
      "transcript-empty",
    );
  }
  return { transcript };
};

/**
 * FR21 - FR22: evaluates the transcript and, only when the feedback is valid, saves the
 * INTERVIEW_ANSWER and INTERVIEW_FEEDBACK rows together in one transaction.
 */
export const submitInterviewAnswer: Handler = async ({ uid }, data) => {
  const sessionId = requireId(data.sessionId, "Interview session");
  const questionId = requireId(data.questionId, "Interview question");
  const transcript = requireString(data.transcript, "Answer transcript", LIMITS.maxTranscriptChars);

  const session = await getOwnedSession(uid, sessionId);
  if (session.status !== SESSION_STATUS.inProgress) {
    throw precondition("This interview session has already ended.", "session-closed");
  }
  const question = must(
    await db().from("interview_questions").select("*").eq("question_id", questionId).maybeSingle(),
  ) as QuestionRow | null;
  if (!question || question.session_id !== sessionId) throw notFound("The interview question was not found.");

  const existing = must(
    await db().from("interview_answers").select("answer_id").eq("question_id", questionId).maybeSingle(),
  );
  if (existing) throw invalidInput("This question has already been answered.", "already-answered");

  const output = await ai.evaluateAnswer(session.job_role, question.question_text, transcript);

  let saved: { answer_id: string; feedback_id: string; submitted_at: string };
  try {
    saved = (must(
      await db().rpc("save_interview_answer", {
        p_question_id: questionId,
        p_transcript: transcript,
        p_answer_score: output.answerScore,
        p_strengths: output.strengths,
        p_weaknesses: output.weaknesses,
        p_suggestions: output.suggestions,
      }),
    ) as typeof saved[])[0];
  } catch (err) {
    // UNIQUE(question_id) rejects a second answer submitted at the same time.
    if (err instanceof DbError && err.code === "23505") {
      throw invalidInput("This question has already been answered.", "already-answered");
    }
    throw err;
  }

  return {
    answer: serialiseAnswer({
      answer_id: saved.answer_id,
      question_id: questionId,
      transcript,
      submitted_at: saved.submitted_at,
    }),
    feedback: serialiseFeedback({ feedback_id: saved.feedback_id, answer_id: saved.answer_id, ...camelToRow(output) }),
  };
};

function camelToRow(o: { answerScore: number; strengths: string[]; weaknesses: string[]; suggestions: string[] }) {
  return { answer_score: o.answerScore, strengths: o.strengths, weaknesses: o.weaknesses, suggestions: o.suggestions };
}

/** Calculates the overall score and marks the session as completed. */
export const completeInterview: Handler = async ({ uid }, data) => {
  const session = await getOwnedSession(uid, requireId(data.sessionId, "Interview session"));
  if (session.status === SESSION_STATUS.cancelled) {
    throw precondition("This interview session was cancelled.", "session-closed");
  }
  if (session.status === SESSION_STATUS.completed) return serialiseSession(session);

  const { questions, feedback } = await loadSessionDetail(session.session_id);
  if (feedback.length < questions.length) {
    throw precondition("Please answer every question before finishing the interview.", "interview-incomplete");
  }
  const overall = Math.round(
    (feedback.reduce((sum, f) => sum + Number(f.answer_score), 0) / feedback.length) * 10,
  ) / 10;
  const updated = must(
    await db().from("interview_sessions").update({
      status: SESSION_STATUS.completed,
      overall_score: overall,
      completed_at: new Date().toISOString(),
    }).eq("session_id", session.session_id).select().single(),
  ) as SessionRow;
  return serialiseSession(updated);
};

/** Ends an unfinished interview. Answers already evaluated remain available in history. */
export const cancelInterview: Handler = async ({ uid }, data) => {
  const session = await getOwnedSession(uid, requireId(data.sessionId, "Interview session"));
  if (session.status === SESSION_STATUS.inProgress) {
    must(
      await db().from("interview_sessions").update({
        status: SESSION_STATUS.cancelled,
        completed_at: new Date().toISOString(),
      }).eq("session_id", session.session_id),
    );
  }
  return { cancelled: true };
};
