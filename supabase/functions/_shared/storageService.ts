import { RESUME_BUCKET } from "./config.ts";
import { db, DbError } from "./db.ts";

/**
 * StorageService (Class Diagram, Section 4.3). Manages uploaded PDF resumes in a
 * private Supabase Storage bucket. Files are stored per user and only the backend
 * (service role) can read or write them.
 */

export const resumePath = (userId: string, resumeId: string) => `${userId}/${resumeId}.pdf`;

/** Uploads the resume and returns its storage path (stored as RESUME.file_url). */
export async function uploadResume(userId: string, resumeId: string, bytes: Uint8Array): Promise<string> {
  const path = resumePath(userId, resumeId);
  const { error } = await db().storage.from(RESUME_BUCKET).upload(path, bytes, {
    contentType: "application/pdf",
    upsert: false,
  });
  if (error) throw new DbError(`Storage upload failed: ${error.message}`);
  return path;
}

export async function deleteFile(path: string): Promise<void> {
  const { error } = await db().storage.from(RESUME_BUCKET).remove([path]);
  if (error) throw new DbError(`Storage delete failed: ${error.message}`);
}

export async function deleteAllUserFiles(userId: string): Promise<void> {
  const bucket = db().storage.from(RESUME_BUCKET);
  for (;;) {
    const { data, error } = await bucket.list(userId, { limit: 100 });
    if (error) throw new DbError(`Storage list failed: ${error.message}`);
    if (!data || data.length === 0) return;
    const { error: removeError } = await bucket.remove(data.map((f) => `${userId}/${f.name}`));
    if (removeError) throw new DbError(`Storage delete failed: ${removeError.message}`);
  }
}
