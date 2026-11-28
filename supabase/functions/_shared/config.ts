/** Backend configuration. Secrets are set with `supabase secrets set` (Section 4.10.1). */
export const env = (name: string, fallback = ""): string => Deno.env.get(name) ?? fallback;

/**
 * Secrets pasted into the dashboard sometimes carry spaces, line breaks, quotes or
 * invisible characters (zero-width spaces, non-breaking spaces, byte-order marks).
 */
export const cleanSecret = (value: string) =>
  value
    .replace(/[​-‍⁠﻿ ]/g, "")
    .trim()
    .replace(/^["'‘’“”]|["'‘’“”]$/g, "")
    .trim();

/** API keys are plain printable ASCII; anything else cannot be sent in an HTTP header. */
export const isUsableApiKey = (value: string) => /^[!-~]+$/.test(value);

function openAiKey(): string {
  const key = cleanSecret(env("OPENAI_API_KEY"));
  if (key && !isUsableApiKey(key)) {
    console.error(
      "OPENAI_API_KEY contains characters that are not allowed in an API key " +
        "(often a copy-paste artefact). Set the secret again with the plain key.",
    );
    return "";
  }
  return key;
}

export const OPENAI = {
  apiKey: openAiKey,
  baseUrl: () => env("OPENAI_BASE_URL", "https://api.openai.com/v1"),
  model: () => env("OPENAI_MODEL", "gpt-4o-mini"),
  sttModel: () => env("OPENAI_STT_MODEL", "whisper-1"),
};

export const RESUME_BUCKET = "resumes";
export const PHOTO_BUCKET = "profile-photos";

export const LIMITS = {
  /** Maximum uploaded resume size (FR07, Section 4.10.4). */
  maxResumeBytes: 5 * 1024 * 1024,
  /** Minimum readable content for an extracted resume. */
  minResumeWords: 30,
  /** Resume text sent to the AI Service is truncated to this length. */
  maxResumeCharsForAi: 15000,
  minJobDescriptionChars: 50,
  maxJobDescriptionChars: 10000,
  maxJobRoleChars: 60,
  maxAudioBytes: 8 * 1024 * 1024,
  maxTranscriptChars: 5000,
  interviewQuestionCount: 5,
  /** Keeps AI processing inside the 30-second target of NFR02. */
  aiTimeoutMs: 25000,
  sttTimeoutMs: 25000,
  maxProfileListItems: 30,
  maxProfileItemChars: 60,
  maxProfileTextChars: 2000,
  /** Profile photo size limit; the app shrinks photos before upload. */
  maxPhotoBytes: 2 * 1024 * 1024,
  /** How long a signed profile-photo link stays valid. */
  photoUrlSeconds: 60 * 60,
};

export const SESSION_STATUS = {
  inProgress: "In Progress",
  completed: "Completed",
  cancelled: "Cancelled",
} as const;
