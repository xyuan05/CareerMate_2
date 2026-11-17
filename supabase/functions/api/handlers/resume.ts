import * as ai from "../../_shared/aiService.ts";
import { LIMITS } from "../../_shared/config.ts";
import { type AnalysisRow, db, getOwnedResume, must, type ResumeRow, serialiseAnalysis, serialiseResume } from "../../_shared/db.ts";
import { invalidInput, precondition } from "../../_shared/errors.ts";
import { extractText } from "../../_shared/resumeTextService.ts";
import * as storage from "../../_shared/storageService.ts";
import { countWords, requireId, validatePdfUpload } from "../../_shared/validation.ts";
import type { Handler } from "../types.ts";

/**
 * FR06 - FR08: validates the PDF, extracts readable text, stores the file in Supabase
 * Storage and creates the RESUME row (Resume Analysis Algorithm, Section 4.9.1).
 */
export const uploadResume: Handler = async ({ uid }, data) => {
  const pdf = validatePdfUpload(data.fileName, data.contentBase64);
  const extractedText = await extractText(pdf.bytes);
  if (countWords(extractedText) < LIMITS.minResumeWords) {
    throw invalidInput(
      "CareerMate could not read enough text from this PDF. It may be a scanned image or empty. " +
        "Please upload a text-based PDF resume.",
      "resume-unreadable",
    );
  }

  const resumeId = crypto.randomUUID();
  const fileUrl = await storage.uploadResume(uid, resumeId, pdf.bytes);
  const result = await db().from("resumes").insert({
    resume_id: resumeId,
    user_id: uid,
    file_name: pdf.fileName,
    file_url: fileUrl,
    extracted_text: extractedText,
  }).select().single();
  if (result.error) {
    // Keep Storage and the database consistent if the insert fails.
    await storage.deleteFile(fileUrl).catch(() => undefined);
  }
  return serialiseResume(must(result) as ResumeRow);
};

export const listResumes: Handler = async ({ uid }) => {
  const rows = must(
    await db().from("resumes").select("*").eq("user_id", uid).order("uploaded_at", { ascending: false }),
  ) as ResumeRow[];
  return rows.map(serialiseResume);
};

/** FR24: deletes a resume, its stored file and (by cascade) the results created from it. */
export const deleteResume: Handler = async ({ uid }, data) => {
  const resume = await getOwnedResume(uid, requireId(data.resumeId, "Resume"));
  await storage.deleteFile(resume.file_url);
  must(await db().from("resumes").delete().eq("resume_id", resume.resume_id));
  return { deleted: true };
};

/** FR09 - FR11: AI resume analysis, scoring and improvement suggestions. */
export const analyseResume: Handler = async ({ uid }, data) => {
  const resume = await getOwnedResume(uid, requireId(data.resumeId, "Resume"));
  if (countWords(resume.extracted_text) < LIMITS.minResumeWords) {
    throw precondition("This resume has no readable text. Please upload another resume.", "resume-unreadable");
  }
  const output = await ai.analyseResume(resume.extracted_text);
  const row = must(
    await db().from("resume_analyses").insert({
      resume_id: resume.resume_id,
      resume_score: output.resumeScore,
      strengths: output.strengths,
      weaknesses: output.weaknesses,
      suggestions: output.suggestions,
    }).select().single(),
  ) as AnalysisRow;
  return serialiseAnalysis(row, resume.file_name);
};
