import {
  type AnalysisRow,
  type CompatibilityRow,
  db,
  getOwnedAnalysis,
  getOwnedCompatibility,
  getOwnedRecommendation,
  getOwnedSession,
  loadSessionDetail,
  must,
  type RecommendationRow,
  serialiseAnalysis,
  serialiseAnswer,
  serialiseCompatibility,
  serialiseFeedback,
  serialiseQuestion,
  serialiseRecommendation,
  serialiseSession,
  type SessionRow,
} from "../../_shared/db.ts";
import { invalidInput } from "../../_shared/errors.ts";
import { requireId } from "../../_shared/validation.ts";
import type { Handler } from "../types.ts";

/** Result types shown in the Result History Interface (Section 4.8.7). */
const TYPES = ["resumeAnalysis", "compatibility", "recommendation", "interview"] as const;
type HistoryType = (typeof TYPES)[number];

function requireType(value: unknown): HistoryType {
  if (typeof value !== "string" || !(TYPES as readonly string[]).includes(value)) {
    throw invalidInput("Unknown result type.");
  }
  return value as HistoryType;
}

function firstLine(text: string, max = 60): string {
  const line = text.split(/\r?\n/).map((l) => l.trim()).find((l) => l.length > 0) ?? "";
  return line.length > max ? `${line.slice(0, max - 1)}…` : line;
}

const iso = (v: string) => new Date(v).toISOString();
const num = (v: number | null) => (v === null ? null : Number(v));

type WithResume<T> = T & { resumes: { user_id: string; file_name: string } };

/** FR23: lists the user's saved results, newest first. Resume-based results are joined to RESUME. */
export const listHistory: Handler = async ({ uid }) => {
  const [analyses, compat, recs, sessions] = await Promise.all([
    db().from("resume_analyses").select("*, resumes!inner(user_id, file_name)").eq("resumes.user_id", uid),
    db().from("compatibility_results").select("*, resumes!inner(user_id, file_name)").eq("resumes.user_id", uid),
    db().from("job_recommendations").select("*").eq("user_id", uid),
    db().from("interview_sessions").select("*").eq("user_id", uid),
  ]);

  const items = [
    ...(must(analyses) as WithResume<AnalysisRow>[]).map((a) => ({
      type: "resumeAnalysis",
      id: a.analysis_id,
      title: a.resumes.file_name,
      subtitle: "Resume analysis",
      score: num(a.resume_score),
      status: null,
      createdAt: iso(a.created_at),
    })),
    ...(must(compat) as WithResume<CompatibilityRow>[]).map((c) => ({
      type: "compatibility",
      id: c.compatibility_id,
      title: firstLine(c.job_description) || "Job description",
      subtitle: c.resumes.file_name,
      score: num(c.compatibility_score),
      status: null,
      createdAt: iso(c.created_at),
    })),
    ...(must(recs) as RecommendationRow[]).map((r) => ({
      type: "recommendation",
      id: r.recommendation_id,
      title: r.job_role,
      subtitle: firstLine(r.reason, 90),
      score: num(r.match_score),
      status: null,
      createdAt: iso(r.created_at),
    })),
    ...(must(sessions) as SessionRow[]).map((s) => ({
      type: "interview",
      id: s.session_id,
      title: s.job_role,
      subtitle: `Mock interview · ${s.status}`,
      score: num(s.overall_score),
      status: s.status,
      createdAt: iso(s.started_at),
    })),
  ];
  return items.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
};

/** Opens one saved result after checking it belongs to the caller. */
export const getHistoryRecord: Handler = async ({ uid }, data) => {
  const type = requireType(data.type);
  const id = requireId(data.id, "Result");
  switch (type) {
    case "resumeAnalysis": {
      const a = await getOwnedAnalysis(uid, id);
      return serialiseAnalysis(a, a.resumes.file_name);
    }
    case "compatibility": {
      const c = await getOwnedCompatibility(uid, id);
      return serialiseCompatibility(c, c.resumes.file_name);
    }
    case "recommendation":
      return serialiseRecommendation(await getOwnedRecommendation(uid, id));
    case "interview": {
      const session = await getOwnedSession(uid, id);
      const { questions, answers, feedback } = await loadSessionDetail(id);
      return {
        session: serialiseSession(session),
        questions: questions.map(serialiseQuestion),
        answers: answers.map(serialiseAnswer),
        feedback: feedback.map(serialiseFeedback),
      };
    }
  }
};

/** FR24: deletes one saved result. Deleting an interview cascades to its questions, answers and feedback. */
export const deleteHistoryRecord: Handler = async ({ uid }, data) => {
  const type = requireType(data.type);
  const id = requireId(data.id, "Result");
  switch (type) {
    case "resumeAnalysis":
      await getOwnedAnalysis(uid, id);
      must(await db().from("resume_analyses").delete().eq("analysis_id", id));
      break;
    case "compatibility":
      await getOwnedCompatibility(uid, id);
      must(await db().from("compatibility_results").delete().eq("compatibility_id", id));
      break;
    case "recommendation":
      await getOwnedRecommendation(uid, id);
      must(await db().from("job_recommendations").delete().eq("recommendation_id", id));
      break;
    case "interview":
      await getOwnedSession(uid, id);
      must(await db().from("interview_sessions").delete().eq("session_id", id));
      break;
  }
  return { deleted: true };
};
