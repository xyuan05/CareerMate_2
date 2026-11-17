import { LIMITS, OPENAI } from "./config.ts";
import { AiResponseError, serviceUnavailable } from "./errors.ts";
import {
  AnswerFeedbackOutput,
  CompatibilityOutput,
  RecommendationOutput,
  ResumeAnalysisOutput,
  validateAnswerFeedback,
  validateCompatibility,
  validateQuestions,
  validateRecommendations,
  validateResumeAnalysis,
} from "./aiResponseValidator.ts";

/**
 * AIService (Class Diagram, Section 4.3). Prepares structured prompts, sends them to the
 * external AI Service through an HTTPS REST API using JSON, and validates the response.
 * CareerMate does not train its own model (Section 4.9).
 */

export interface ProfileContext {
  fullName?: string;
  education: string;
  skills: string[];
  experience: string;
  careerInterests: string[];
  preferredJobRoles: string[];
}

const COACH =
  "You are CareerMate, an AI career-preparation assistant for fresh graduates and final-year university students. " +
  "Be specific, constructive, honest and concise. Never invent facts that are not in the provided input. " +
  "Respond ONLY with a single JSON object that exactly follows the requested schema.";

export async function analyseResume(resumeText: string): Promise<ResumeAnalysisOutput> {
  const json = await chatJson(
    COACH +
      " Evaluate the resume against these criteria: education, skills, experience, projects, achievements, " +
      "document completeness, clarity, use of action verbs and quantified results, and ATS keyword suitability. " +
      'Schema: {"resumeScore": number 0-100, "strengths": string[3-6], "weaknesses": string[2-6], ' +
      '"suggestions": string[3-6]}. Each suggestion must be an actionable improvement.',
    `Resume text:\n"""\n${truncate(resumeText, LIMITS.maxResumeCharsForAi)}\n"""`,
  );
  return validateResumeAnalysis(json);
}

export async function assessCompatibility(resumeText: string, jobDescription: string): Promise<CompatibilityOutput> {
  const json = await chatJson(
    COACH +
      " Compare the resume with the job description. Consider skills, qualifications, experience and the stated " +
      "job requirements. matchedSkills = skills in the resume that the job needs; matchedRequirements = job " +
      "requirements the resume satisfies; skillGaps = important requirements in the job description that are " +
      "missing or weak in the resume. " +
      'Schema: {"compatibilityScore": number 0-100, "matchedSkills": string[], "matchedRequirements": string[], ' +
      '"skillGaps": string[], "suggestions": string[2-6]}.',
    `Resume text:\n"""\n${truncate(resumeText, LIMITS.maxResumeCharsForAi)}\n"""\n\n` +
      `Job description:\n"""\n${jobDescription}\n"""`,
  );
  return validateCompatibility(json);
}

export async function recommendJobRoles(profile: ProfileContext, resumeText: string): Promise<RecommendationOutput[]> {
  const json = await chatJson(
    COACH +
      " Recommend 4 to 5 suitable entry-level or junior job roles based on the user's education, skills, " +
      "experience, career interests, preferred job roles and resume. matchScore reflects how well the user " +
      "currently fits the role. nextSteps are concrete actions such as a skill to develop or a course to take. " +
      'Schema: {"recommendations": [{"jobRole": string, "reason": string, "matchScore": number 0-100, ' +
      '"matchingSkills": string[], "improvementAreas": string[], "nextSteps": string[1-3]}]}.',
    JSON.stringify({
      education: profile.education,
      skills: profile.skills,
      experience: profile.experience,
      careerInterests: profile.careerInterests,
      preferredJobRoles: profile.preferredJobRoles,
      resumeText: truncate(resumeText, LIMITS.maxResumeCharsForAi),
    }),
  );
  return validateRecommendations(json);
}

export async function generateInterviewQuestions(jobRole: string, profile: ProfileContext | null): Promise<string[]> {
  const count = LIMITS.interviewQuestionCount;
  const background = profile
    ? `\nCandidate background (use only to tailor difficulty): education: ${profile.education || "not provided"}; ` +
      `skills: ${profile.skills.join(", ") || "not provided"}.`
    : "";
  const json = await chatJson(
    COACH +
      ` Generate exactly ${count} distinct mock-interview questions for a fresh-graduate candidate applying for ` +
      "the given job role. Mix behavioural, situational and role-specific technical questions, ordered from " +
      "introductory to more challenging. Each question must be answerable verbally in about 1-2 minutes. " +
      `Schema: {"questions": string[${count}]}.`,
    `Job role: ${jobRole}${background}`,
  );
  return validateQuestions(json, count);
}

export async function evaluateAnswer(jobRole: string, question: string, transcript: string): Promise<AnswerFeedbackOutput> {
  const json = await chatJson(
    COACH +
      " Evaluate the candidate's spoken interview answer (provided as a speech-to-text transcript, so ignore minor " +
      "transcription errors). Judge relevance to the question, clarity, structure (e.g. STAR), completeness and " +
      "evidence. A very short or off-topic answer must receive a low score. " +
      'Schema: {"answerScore": number 0-100, "strengths": string[0-4], "weaknesses": string[0-4], ' +
      '"suggestions": string[1-4]}.',
    `Job role: ${jobRole}\nQuestion: ${question}\nAnswer transcript:\n"""\n${transcript}\n"""`,
  );
  return validateAnswerFeedback(json);
}

function truncate(value: string, max: number): string {
  return value.length > max ? value.slice(0, max) : value;
}

async function chatJson(system: string, user: string): Promise<unknown> {
  const apiKey = OPENAI.apiKey();
  if (!apiKey) {
    console.error("OPENAI_API_KEY secret is not configured");
    throw serviceUnavailable("The AI Service is not configured. Please try again later.", "ai-unavailable");
  }

  let response: Response;
  try {
    response = await fetch(`${OPENAI.baseUrl()}/chat/completions`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model: OPENAI.model(),
        temperature: 0.3,
        response_format: { type: "json_object" },
        messages: [
          { role: "system", content: system },
          { role: "user", content: user },
        ],
      }),
      signal: AbortSignal.timeout(LIMITS.aiTimeoutMs),
    });
  } catch (err) {
    const timedOut = err instanceof Error && (err.name === "TimeoutError" || err.name === "AbortError");
    console.warn("AI Service request failed", { timedOut, message: String(err) });
    throw serviceUnavailable(
      timedOut
        ? "The AI Service took too long to respond. Please try again."
        : "The AI Service could not be reached. Please check your connection and try again.",
      timedOut ? "ai-timeout" : "ai-unavailable",
    );
  }

  if (!response.ok) {
    const body = await response.text().catch(() => "");
    console.warn("AI Service returned an error", { status: response.status, body: body.slice(0, 500) });
    throw serviceUnavailable(
      response.status === 429
        ? "The AI Service is busy right now. Please wait a moment and try again."
        : "The AI Service is currently unavailable. Please try again.",
      "ai-unavailable",
    );
  }

  const body = (await response.json()) as {
    choices?: { message?: { content?: string } }[];
  };
  const content = body.choices?.[0]?.message?.content;
  if (typeof content !== "string") throw new AiResponseError("Missing message content");
  try {
    return JSON.parse(content);
  } catch {
    throw new AiResponseError("Response content is not valid JSON");
  }
}
