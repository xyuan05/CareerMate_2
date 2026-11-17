import { LIMITS, OPENAI } from "./config.ts";
import { serviceUnavailable } from "./errors.ts";
import type { ValidatedAudio } from "./validation.ts";

/**
 * SpeechToTextService (Class Diagram, Section 4.3). Sends the recorded answer to the
 * external Speech-to-Text Service and returns the transcript. The audio is processed in
 * memory only and is not stored by CareerMate (Section 4.10.2).
 */
export async function transcribe(audio: ValidatedAudio): Promise<string> {
  const apiKey = OPENAI.apiKey();
  if (!apiKey) {
    console.error("OPENAI_API_KEY secret is not configured");
    throw serviceUnavailable("The Speech-to-Text Service is not configured.", "stt-unavailable");
  }

  const form = new FormData();
  form.append("model", OPENAI.sttModel());
  form.append("language", "en");
  form.append("response_format", "json");
  form.append(
    "file",
    new Blob([new Uint8Array(audio.bytes)], { type: audio.mimeType }),
    `answer.${audio.extension}`,
  );

  let response: Response;
  try {
    response = await fetch(`${OPENAI.baseUrl()}/audio/transcriptions`, {
      method: "POST",
      headers: { Authorization: `Bearer ${apiKey}` },
      body: form,
      signal: AbortSignal.timeout(LIMITS.sttTimeoutMs),
    });
  } catch (err) {
    console.warn("Speech-to-Text request failed", { message: String(err) });
    throw serviceUnavailable(
      "The Speech-to-Text Service could not process your recording. Please try again.",
      "stt-unavailable",
    );
  }

  if (!response.ok) {
    const body = await response.text().catch(() => "");
    console.warn("Speech-to-Text Service returned an error", { status: response.status, body: body.slice(0, 500) });
    throw serviceUnavailable(
      "The Speech-to-Text Service is currently unavailable. Please try again.",
      "stt-unavailable",
    );
  }

  const body = (await response.json()) as { text?: unknown };
  return typeof body.text === "string" ? body.text.trim().slice(0, LIMITS.maxTranscriptChars) : "";
}
