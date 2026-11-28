import { decodeBase64 } from "@std/encoding/base64";

import { LIMITS } from "./config.ts";
import { invalidInput } from "./errors.ts";

/** Input validation performed by the backend before any processing (Section 4.10.1). */

export function requireString(value: unknown, field: string, maxChars: number, minChars = 1): string {
  if (typeof value !== "string") throw invalidInput(`${field} is required.`);
  const trimmed = value.trim();
  if (trimmed.length < minChars) {
    throw invalidInput(
      minChars <= 1 ? `${field} is required.` : `${field} must be at least ${minChars} characters.`,
    );
  }
  if (trimmed.length > maxChars) {
    throw invalidInput(`${field} must be at most ${maxChars} characters.`);
  }
  return trimmed;
}

export function optionalString(value: unknown, field: string, maxChars: number): string {
  if (value === undefined || value === null) return "";
  if (typeof value !== "string") throw invalidInput(`${field} must be text.`);
  const trimmed = value.trim();
  if (trimmed.length > maxChars) {
    throw invalidInput(`${field} must be at most ${maxChars} characters.`);
  }
  return trimmed;
}

export function stringList(value: unknown, field: string): string[] {
  if (value === undefined || value === null) return [];
  if (!Array.isArray(value)) throw invalidInput(`${field} must be a list.`);
  const seen = new Set<string>();
  const result: string[] = [];
  for (const item of value) {
    if (typeof item !== "string") throw invalidInput(`${field} must contain text only.`);
    const trimmed = item.trim();
    if (!trimmed) continue;
    if (trimmed.length > LIMITS.maxProfileItemChars) {
      throw invalidInput(`Each ${field} entry must be at most ${LIMITS.maxProfileItemChars} characters.`);
    }
    const key = trimmed.toLowerCase();
    if (seen.has(key)) continue;
    seen.add(key);
    result.push(trimmed);
  }
  if (result.length > LIMITS.maxProfileListItems) {
    throw invalidInput(`${field} can contain at most ${LIMITS.maxProfileListItems} entries.`);
  }
  return result;
}

export function requireId(value: unknown, field: string): string {
  if (typeof value !== "string" || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value)) {
    throw invalidInput(`${field} is missing or invalid.`);
  }
  return value;
}

export interface ValidatedPdf {
  fileName: string;
  bytes: Uint8Array;
}

/** FR07: verify the uploaded file is a PDF within the accepted size. */
export function validatePdfUpload(fileName: unknown, contentBase64: unknown): ValidatedPdf {
  const name = requireString(fileName, "File name", 200);
  if (!name.toLowerCase().endsWith(".pdf")) {
    throw invalidInput("Only PDF resumes are supported. Please select a .pdf file.", "invalid-file-type");
  }
  if (typeof contentBase64 !== "string" || contentBase64.length === 0) {
    throw invalidInput("No file content was received. Please select the file again.", "empty-file");
  }
  // Base64 inflates size by ~4/3; reject oversize payloads before decoding.
  if (contentBase64.length > Math.ceil((LIMITS.maxResumeBytes * 4) / 3) + 4) {
    throw invalidInput(tooLargeMessage(), "file-too-large");
  }
  const bytes = decodeBase64Safe(contentBase64);
  if (bytes.length === 0) {
    throw invalidInput("The selected file is empty.", "empty-file");
  }
  if (bytes.length > LIMITS.maxResumeBytes) {
    throw invalidInput(tooLargeMessage(), "file-too-large");
  }
  if (new TextDecoder("latin1").decode(bytes.subarray(0, 5)) !== "%PDF-") {
    throw invalidInput(
      "This file is not a valid PDF document. Please select another resume.",
      "invalid-file-type",
    );
  }
  return { fileName: name, bytes };
}

function tooLargeMessage(): string {
  return `The resume is larger than ${LIMITS.maxResumeBytes / (1024 * 1024)} MB. Please upload a smaller PDF.`;
}

export function countWords(text: string): number {
  return text.split(/\s+/).filter((w) => w.length > 0).length;
}

/** Collapses whitespace produced by PDF extraction while keeping line breaks. */
export function normaliseExtractedText(raw: string): string {
  return raw
    .replace(/\r\n?/g, "\n")
    .replace(/[ \t\f\v]+/g, " ")
    .replace(/ *\n */g, "\n")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

export function validateJobDescription(value: unknown): string {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw invalidInput("Please enter or paste a job description.", "job-description-missing");
  }
  const jd = value.trim();
  if (jd.length < LIMITS.minJobDescriptionChars) {
    throw invalidInput(
      `The job description is too short. Please include at least ${LIMITS.minJobDescriptionChars} characters describing the role and its requirements.`,
      "job-description-too-short",
    );
  }
  if (jd.length > LIMITS.maxJobDescriptionChars) {
    throw invalidInput(
      `The job description must be at most ${LIMITS.maxJobDescriptionChars} characters.`,
      "job-description-too-long",
    );
  }
  return jd;
}

export function validateJobRole(value: unknown): string {
  if (typeof value !== "string" || value.trim().length < 2) {
    throw invalidInput("Please select or enter a job role.", "job-role-invalid");
  }
  const role = value.trim().replace(/\s+/g, " ");
  if (role.length > LIMITS.maxJobRoleChars) {
    throw invalidInput(`The job role must be at most ${LIMITS.maxJobRoleChars} characters.`, "job-role-invalid");
  }
  if (!/^[\p{L}\p{N}][\p{L}\p{N} .,&/+#()'-]*$/u.test(role)) {
    throw invalidInput("The job role contains unsupported characters.", "job-role-invalid");
  }
  return role;
}

const ALLOWED_AUDIO_TYPES: Record<string, string> = {
  "audio/mp4": "m4a",
  "audio/m4a": "m4a",
  "audio/aac": "m4a",
  "audio/mpeg": "mp3",
  "audio/wav": "wav",
  "audio/webm": "webm",
  "audio/ogg": "ogg",
};

export interface ValidatedAudio {
  bytes: Uint8Array;
  mimeType: string;
  extension: string;
}

export function validateAudio(contentBase64: unknown, mimeType: unknown): ValidatedAudio {
  if (typeof mimeType !== "string" || !(mimeType in ALLOWED_AUDIO_TYPES)) {
    throw invalidInput("Unsupported audio format.", "invalid-audio");
  }
  if (typeof contentBase64 !== "string" || contentBase64.length === 0) {
    throw invalidInput("No recording was received. Please record your answer again.", "invalid-audio");
  }
  const bytes = decodeBase64Safe(contentBase64);
  if (bytes.length < 1000) {
    throw invalidInput("The recording is too short. Please record your answer again.", "recording-too-short");
  }
  if (bytes.length > LIMITS.maxAudioBytes) {
    throw invalidInput("The recording is too long. Please keep answers under 3 minutes.", "recording-too-long");
  }
  return { bytes, mimeType, extension: ALLOWED_AUDIO_TYPES[mimeType] };
}

const PHOTO_TYPES: Record<string, string> = {
  "image/jpeg": "jpg",
  "image/png": "png",
  "image/webp": "webp",
};

export interface ValidatedPhoto {
  bytes: Uint8Array;
  mimeType: string;
  extension: string;
}

/** Checks a profile photo's declared type against its first bytes and its size. */
export function validatePhotoUpload(contentBase64: unknown, mimeType: unknown): ValidatedPhoto {
  if (typeof mimeType !== "string" || !(mimeType in PHOTO_TYPES)) {
    throw invalidInput("Please choose a JPG, PNG or WebP photo.", "invalid-photo-type");
  }
  if (typeof contentBase64 !== "string" || contentBase64.length === 0) {
    throw invalidInput("No photo was received. Please choose it again.", "empty-file");
  }
  if (contentBase64.length > Math.ceil((LIMITS.maxPhotoBytes * 4) / 3) + 4) {
    throw invalidInput(photoTooLarge(), "file-too-large");
  }
  const bytes = decodeBase64Safe(contentBase64);
  if (bytes.length === 0) throw invalidInput("The selected photo is empty.", "empty-file");
  if (bytes.length > LIMITS.maxPhotoBytes) throw invalidInput(photoTooLarge(), "file-too-large");
  if (!matchesImageSignature(bytes, mimeType)) {
    throw invalidInput("This file is not a valid image. Please choose another photo.", "invalid-photo-type");
  }
  return { bytes, mimeType, extension: PHOTO_TYPES[mimeType] };
}

function photoTooLarge(): string {
  return `The photo is larger than ${LIMITS.maxPhotoBytes / (1024 * 1024)} MB. Please choose a smaller one.`;
}

function matchesImageSignature(b: Uint8Array, mimeType: string): boolean {
  const ascii = (start: number, end: number) => new TextDecoder("latin1").decode(b.subarray(start, end));
  switch (mimeType) {
    case "image/jpeg":
      return b.length > 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff;
    case "image/png":
      return b.length > 8 && b[0] === 0x89 && ascii(1, 4) === "PNG";
    case "image/webp":
      return b.length > 12 && ascii(0, 4) === "RIFF" && ascii(8, 12) === "WEBP";
    default:
      return false;
  }
}

function decodeBase64Safe(value: string): Uint8Array {
  try {
    return decodeBase64(value);
  } catch {
    throw invalidInput("The file content could not be read. Please try again.", "invalid-encoding");
  }
}
