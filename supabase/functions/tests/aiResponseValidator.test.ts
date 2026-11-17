import assert from "node:assert/strict";
import { describe, it } from "node:test";

import { AiResponseError } from "../_shared/errors.ts";
import {
  validateAnswerFeedback,
  validateCompatibility,
  validateQuestions,
  validateRecommendations,
  validateResumeAnalysis,
} from "../_shared/aiResponseValidator.ts";

describe("AI response validation (NFR15)", () => {
  it("accepts a complete resume analysis and rounds the score", () => {
    const result = validateResumeAnalysis({
      resumeScore: 72.345,
      strengths: ["Clear education section"],
      weaknesses: ["Few metrics"],
      suggestions: ["Quantify project outcomes"],
    });
    assert.equal(result.resumeScore, 72.3);
    assert.deepEqual(result.suggestions, ["Quantify project outcomes"]);
  });

  it("rejects missing fields and out-of-range scores", () => {
    assert.throws(() => validateResumeAnalysis({ resumeScore: 80, strengths: ["x"] }), AiResponseError);
    assert.throws(
      () => validateResumeAnalysis({ resumeScore: 140, strengths: ["a"], weaknesses: ["b"], suggestions: ["c"] }),
      AiResponseError,
    );
    assert.throws(() => validateResumeAnalysis("not json"), AiResponseError);
  });

  it("allows empty skill lists in compatibility results but requires suggestions", () => {
    const ok = validateCompatibility({
      compatibilityScore: "55",
      matchedSkills: [],
      matchedRequirements: ["Degree in IT"],
      skillGaps: ["Docker"],
      suggestions: ["Learn Docker basics"],
    });
    assert.equal(ok.compatibilityScore, 55);
    assert.throws(
      () =>
        validateCompatibility({
          compatibilityScore: 55,
          matchedSkills: [],
          matchedRequirements: [],
          skillGaps: [],
          suggestions: [],
        }),
      AiResponseError,
    );
  });

  it("sorts recommendations by match score and removes duplicate roles", () => {
    const rec = (jobRole: string, matchScore: number) => ({
      jobRole,
      reason: "Fits your skills",
      matchScore,
      matchingSkills: ["SQL"],
      improvementAreas: [],
      nextSteps: ["Build a portfolio project"],
    });
    const result = validateRecommendations({
      recommendations: [rec("Data Analyst", 70), rec("Software Engineer", 85), rec("data analyst", 60), rec("QA Engineer", 65)],
    });
    assert.deepEqual(
      result.map((r) => r.jobRole),
      ["Software Engineer", "Data Analyst", "QA Engineer"],
    );
  });

  it("requires the expected number of distinct interview questions", () => {
    const five = ["q1", "q2", "q3", "q4", "q5"];
    assert.deepEqual(validateQuestions({ questions: five }, 5), five);
    assert.throws(() => validateQuestions({ questions: ["q1", "q1", "q2", "q3", "q4"] }, 5), AiResponseError);
  });

  it("validates answer feedback", () => {
    const fb = validateAnswerFeedback({ answerScore: 64, strengths: [], weaknesses: ["Too short"], suggestions: ["Use STAR"] });
    assert.equal(fb.answerScore, 64);
    assert.throws(() => validateAnswerFeedback({ answerScore: 64, strengths: [], weaknesses: [] }), AiResponseError);
  });
});
