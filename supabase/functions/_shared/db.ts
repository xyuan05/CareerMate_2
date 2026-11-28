import { createClient, type SupabaseClient } from "@supabase/supabase-js";

import { env } from "./config.ts";
import { forbidden, notFound } from "./errors.ts";

/**
 * DatabaseService (Class Diagram, Section 4.3). All database and storage access goes
 * through the backend using the service role. Tables have Row Level Security with no
 * policies, so the app cannot reach them directly. Ownership of every requested
 * record is checked here before it is read, changed or deleted (NFR06).
 */

let client: SupabaseClient | null = null;

export function db(): SupabaseClient {
  if (!client) {
    client = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), {
      auth: { persistSession: false, autoRefreshToken: false },
    });
  }
  return client;
}

/** A failed database call. `code` is the Postgres error code (e.g. 23505 = unique violation). */
export class DbError extends Error {
  constructor(message: string, readonly code?: string) {
    super(message);
  }
}

export function must<T>(result: { data: T | null; error: { message: string; code?: string } | null }): T {
  if (result.error) throw new DbError(result.error.message, result.error.code);
  return result.data as T;
}

// ---- Row shapes (Tables 4.2 - 4.11, snake_case columns) ----

export interface ProfileRow {
  user_id: string;
  full_name: string;
  education: string;
  skills: string[];
  experience: string;
  career_interests: string[];
  preferred_job_roles: string[];
  /** Storage path of the profile photo; '' or missing = no photo. */
  photo_path?: string;
}

export interface ResumeRow {
  resume_id: string;
  user_id: string;
  file_name: string;
  file_url: string;
  extracted_text: string;
  uploaded_at: string;
}

export interface AnalysisRow {
  analysis_id: string;
  resume_id: string;
  resume_score: number;
  strengths: string[];
  weaknesses: string[];
  suggestions: string[];
  created_at: string;
}

export interface CompatibilityRow {
  compatibility_id: string;
  resume_id: string;
  job_description: string;
  compatibility_score: number;
  matched_skills: string[];
  matched_requirements: string[];
  skill_gaps: string[];
  suggestions: string[];
  created_at: string;
}

export interface RecommendationRow {
  recommendation_id: string;
  user_id: string;
  job_role: string;
  reason: string;
  match_score: number;
  matching_skills: string[];
  improvement_areas: string[];
  next_steps: string[];
  created_at: string;
}

export interface SessionRow {
  session_id: string;
  user_id: string;
  job_role: string;
  status: string;
  overall_score: number | null;
  started_at: string;
  completed_at: string | null;
}

export interface QuestionRow {
  question_id: string;
  session_id: string;
  question_text: string;
  sequence_number: number;
}

export interface AnswerRow {
  answer_id: string;
  question_id: string;
  transcript: string;
  submitted_at: string;
}

export interface FeedbackRow {
  feedback_id: string;
  answer_id: string;
  answer_score: number;
  strengths: string[];
  weaknesses: string[];
  suggestions: string[];
}

// ---- Ownership-checked lookups ----

export async function getOwnedResume(uid: string, resumeId: string): Promise<ResumeRow> {
  const row = must(await db().from("resumes").select("*").eq("resume_id", resumeId).maybeSingle()) as ResumeRow | null;
  if (!row) throw notFound("The resume was not found. It may have been deleted.");
  if (row.user_id !== uid) throw forbidden();
  return row;
}

export async function getOwnedAnalysis(uid: string, id: string) {
  const row = must(
    await db().from("resume_analyses").select("*, resumes(user_id, file_name)").eq("analysis_id", id).maybeSingle(),
  ) as (AnalysisRow & { resumes: { user_id: string; file_name: string } }) | null;
  if (!row) throw notFound("The resume analysis was not found. It may have been deleted.");
  if (row.resumes.user_id !== uid) throw forbidden();
  return row;
}

export async function getOwnedCompatibility(uid: string, id: string) {
  const row = must(
    await db().from("compatibility_results").select("*, resumes(user_id, file_name)").eq("compatibility_id", id)
      .maybeSingle(),
  ) as (CompatibilityRow & { resumes: { user_id: string; file_name: string } }) | null;
  if (!row) throw notFound("The compatibility result was not found. It may have been deleted.");
  if (row.resumes.user_id !== uid) throw forbidden();
  return row;
}

export async function getOwnedRecommendation(uid: string, id: string): Promise<RecommendationRow> {
  const row = must(
    await db().from("job_recommendations").select("*").eq("recommendation_id", id).maybeSingle(),
  ) as RecommendationRow | null;
  if (!row) throw notFound("The recommendation was not found. It may have been deleted.");
  if (row.user_id !== uid) throw forbidden();
  return row;
}

export async function getOwnedSession(uid: string, sessionId: string): Promise<SessionRow> {
  const row = must(
    await db().from("interview_sessions").select("*").eq("session_id", sessionId).maybeSingle(),
  ) as SessionRow | null;
  if (!row) throw notFound("The interview session was not found. It may have been deleted.");
  if (row.user_id !== uid) throw forbidden();
  return row;
}

export async function getProfile(uid: string): Promise<ProfileRow | null> {
  return must(await db().from("user_profiles").select("*").eq("user_id", uid).maybeSingle()) as ProfileRow | null;
}

/** A session's questions (in order) with their answers and feedback, via joins. */
export async function loadSessionDetail(sessionId: string) {
  const rows = must(
    await db()
      .from("interview_questions")
      .select("*, interview_answers(*, interview_feedback(*))")
      .eq("session_id", sessionId)
      .order("sequence_number"),
  ) as (QuestionRow & {
    interview_answers: (AnswerRow & { interview_feedback: FeedbackRow | FeedbackRow[] | null }) | AnswerRow[] | null;
  })[];

  const questions: QuestionRow[] = [];
  const answers: AnswerRow[] = [];
  const feedback: FeedbackRow[] = [];
  for (const row of rows) {
    const { interview_answers, ...question } = row;
    questions.push(question);
    const answer = first(interview_answers) as (AnswerRow & { interview_feedback?: unknown }) | null;
    if (answer) {
      const { interview_feedback, ...plainAnswer } = answer;
      answers.push(plainAnswer);
      const fb = first(interview_feedback as FeedbackRow | FeedbackRow[] | null);
      if (fb) feedback.push(fb);
    }
  }
  return { questions, answers, feedback };
}

/** PostgREST returns a one-to-one embed as an object, or as an array in some cases. */
function first<T>(value: T | T[] | null | undefined): T | null {
  if (Array.isArray(value)) return value[0] ?? null;
  return value ?? null;
}

// ---- Serialisers: rows -> the JSON the mobile app reads (camelCase, ISO dates) ----

const iso = (v: string | null | undefined) => (v ? new Date(v).toISOString() : null);
const num = (v: number | string | null) => (v === null ? null : Number(v));

export const serialiseProfile = (p: ProfileRow | null, email: string | null, photoUrl: string | null = null) => ({
  userID: p?.user_id ?? null,
  email,
  fullName: p?.full_name ?? "",
  education: p?.education ?? "",
  skills: p?.skills ?? [],
  experience: p?.experience ?? "",
  careerInterests: p?.career_interests ?? [],
  preferredJobRoles: p?.preferred_job_roles ?? [],
  photoUrl,
});

export const serialiseResume = (r: ResumeRow) => ({
  resumeID: r.resume_id,
  fileName: r.file_name,
  uploadedAt: iso(r.uploaded_at),
  wordCount: r.extracted_text.split(/\s+/).filter(Boolean).length,
});

export const serialiseAnalysis = (a: AnalysisRow, fileName: string | null) => ({
  analysisID: a.analysis_id,
  resumeID: a.resume_id,
  fileName,
  resumeScore: num(a.resume_score),
  strengths: a.strengths,
  weaknesses: a.weaknesses,
  suggestions: a.suggestions,
  createdAt: iso(a.created_at),
});

export const serialiseCompatibility = (c: CompatibilityRow, fileName: string | null) => ({
  compatibilityID: c.compatibility_id,
  resumeID: c.resume_id,
  fileName,
  jobDescription: c.job_description,
  compatibilityScore: num(c.compatibility_score),
  matchedSkills: c.matched_skills,
  matchedRequirements: c.matched_requirements,
  skillGaps: c.skill_gaps,
  suggestions: c.suggestions,
  createdAt: iso(c.created_at),
});

export const serialiseRecommendation = (r: RecommendationRow) => ({
  recommendationID: r.recommendation_id,
  jobRole: r.job_role,
  reason: r.reason,
  matchScore: num(r.match_score),
  matchingSkills: r.matching_skills,
  improvementAreas: r.improvement_areas,
  nextSteps: r.next_steps,
  createdAt: iso(r.created_at),
});

export const serialiseSession = (s: SessionRow) => ({
  sessionID: s.session_id,
  jobRole: s.job_role,
  status: s.status,
  overallScore: num(s.overall_score),
  startedAt: iso(s.started_at),
  completedAt: iso(s.completed_at),
});

export const serialiseQuestion = (q: QuestionRow) => ({
  questionID: q.question_id,
  sessionID: q.session_id,
  questionText: q.question_text,
  sequenceNumber: q.sequence_number,
});

export const serialiseAnswer = (a: AnswerRow) => ({
  answerID: a.answer_id,
  questionID: a.question_id,
  transcript: a.transcript,
  submittedAt: iso(a.submitted_at),
});

export const serialiseFeedback = (f: FeedbackRow) => ({
  feedbackID: f.feedback_id,
  answerID: f.answer_id,
  answerScore: num(f.answer_score),
  strengths: f.strengths,
  weaknesses: f.weaknesses,
  suggestions: f.suggestions,
});
