import { AiResponseError } from "./errors.ts";

/**
 * Validates structured responses returned by the external AI Service before they are
 * stored or displayed (Section 4.9, NFR15). Every function throws AiResponseError when
 * a required field is missing or malformed.
 */

const MAX_ITEMS = 8;
const MAX_ITEM_CHARS = 400;

export interface ResumeAnalysisOutput {
  resumeScore: number;
  strengths: string[];
  weaknesses: string[];
  suggestions: string[];
}

export interface CompatibilityOutput {
  compatibilityScore: number;
  matchedSkills: string[];
  matchedRequirements: string[];
  skillGaps: string[];
  suggestions: string[];
}

export interface RecommendationOutput {
  jobRole: string;
  reason: string;
  matchScore: number;
  matchingSkills: string[];
  improvementAreas: string[];
  nextSteps: string[];
}

export interface AnswerFeedbackOutput {
  answerScore: number;
  strengths: string[];
  weaknesses: string[];
  suggestions: string[];
}

function asObject(value: unknown, what: string): Record<string, unknown> {
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    throw new AiResponseError(`${what} is not an object`);
  }
  return value as Record<string, unknown>;
}

export function score(value: unknown, field: string): number {
  const n = typeof value === "string" && value.trim() !== "" ? Number(value) : value;
  if (typeof n !== "number" || !Number.isFinite(n) || n < 0 || n > 100) {
    throw new AiResponseError(`${field} must be a number between 0 and 100`);
  }
  return Math.round(n * 10) / 10;
}

export function text(value: unknown, field: string, maxChars = 1000): string {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new AiResponseError(`${field} must be a non-empty string`);
  }
  return value.trim().slice(0, maxChars);
}

/** A list of non-empty strings. `minItems` = 0 allows an empty list (e.g. no skill gaps). */
export function list(value: unknown, field: string, minItems = 1): string[] {
  if (!Array.isArray(value)) throw new AiResponseError(`${field} must be a list`);
  const items = value
    .filter((v): v is string => typeof v === "string")
    .map((v) => v.trim())
    .filter((v) => v.length > 0)
    .map((v) => v.slice(0, MAX_ITEM_CHARS))
    .slice(0, MAX_ITEMS);
  if (items.length < minItems) {
    throw new AiResponseError(`${field} must contain at least ${minItems} item(s)`);
  }
  return items;
}

export function validateResumeAnalysis(raw: unknown): ResumeAnalysisOutput {
  const o = asObject(raw, "Resume analysis");
  return {
    resumeScore: score(o.resumeScore, "resumeScore"),
    strengths: list(o.strengths, "strengths"),
    weaknesses: list(o.weaknesses, "weaknesses"),
    suggestions: list(o.suggestions, "suggestions"),
  };
}

export function validateCompatibility(raw: unknown): CompatibilityOutput {
  const o = asObject(raw, "Compatibility result");
  return {
    compatibilityScore: score(o.compatibilityScore, "compatibilityScore"),
    matchedSkills: list(o.matchedSkills, "matchedSkills", 0),
    matchedRequirements: list(o.matchedRequirements, "matchedRequirements", 0),
    skillGaps: list(o.skillGaps, "skillGaps", 0),
    suggestions: list(o.suggestions, "suggestions"),
  };
}

export function validateRecommendations(raw: unknown): RecommendationOutput[] {
  const o = asObject(raw, "Recommendations");
  if (!Array.isArray(o.recommendations) || o.recommendations.length < 3) {
    throw new AiResponseError("recommendations must contain at least 3 roles");
  }
  const seen = new Set<string>();
  const result: RecommendationOutput[] = [];
  for (const item of o.recommendations.slice(0, 6)) {
    const r = asObject(item, "Recommendation");
    const jobRole = text(r.jobRole, "jobRole", 80);
    if (seen.has(jobRole.toLowerCase())) continue;
    seen.add(jobRole.toLowerCase());
    result.push({
      jobRole,
      reason: text(r.reason, "reason"),
      matchScore: score(r.matchScore, "matchScore"),
      matchingSkills: list(r.matchingSkills, "matchingSkills", 0),
      improvementAreas: list(r.improvementAreas, "improvementAreas", 0),
      nextSteps: list(r.nextSteps, "nextSteps", 0),
    });
  }
  if (result.length < 3) throw new AiResponseError("recommendations must contain at least 3 distinct roles");
  return result.sort((a, b) => b.matchScore - a.matchScore);
}

export function validateQuestions(raw: unknown, expectedCount: number): string[] {
  const o = asObject(raw, "Interview questions");
  const questions = list(o.questions, "questions", expectedCount).map((q) => q.slice(0, 300));
  const unique = [...new Set(questions)];
  if (unique.length < expectedCount) {
    throw new AiResponseError(`Expected ${expectedCount} distinct questions`);
  }
  return unique.slice(0, expectedCount);
}

export function validateAnswerFeedback(raw: unknown): AnswerFeedbackOutput {
  const o = asObject(raw, "Answer feedback");
  return {
    answerScore: score(o.answerScore, "answerScore"),
    strengths: list(o.strengths, "strengths", 0),
    weaknesses: list(o.weaknesses, "weaknesses", 0),
    suggestions: list(o.suggestions, "suggestions"),
  };
}
