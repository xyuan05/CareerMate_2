import { LIMITS, PHOTO_BUCKET, RESUME_BUCKET } from "./config.ts";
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

/** Stores a new profile photo under a fresh name (so cached links never show an old photo). */
export async function uploadProfilePhoto(
  userId: string,
  bytes: Uint8Array,
  mimeType: string,
  extension: string,
): Promise<string> {
  const path = `${userId}/photo-${Date.now()}.${extension}`;
  const { error } = await db().storage.from(PHOTO_BUCKET).upload(path, bytes, {
    contentType: mimeType,
    upsert: false,
  });
  if (error) throw new DbError(`Storage upload failed: ${error.message}`);
  return path;
}

export async function deleteProfilePhoto(path: string): Promise<void> {
  if (!path) return;
  const { error } = await db().storage.from(PHOTO_BUCKET).remove([path]);
  if (error) throw new DbError(`Storage delete failed: ${error.message}`);
}

/** Short-lived link the app uses to show the private photo; null when there is none. */
export async function profilePhotoUrl(path: string | null | undefined): Promise<string | null> {
  if (!path) return null;
  const { data, error } = await db().storage.from(PHOTO_BUCKET).createSignedUrl(path, LIMITS.photoUrlSeconds);
  if (error) {
    console.warn("Could not sign profile photo URL", error.message);
    return null;
  }
  return data.signedUrl;
}

export async function deleteAllUserFiles(userId: string): Promise<void> {
  await clearFolder(RESUME_BUCKET, userId);
  await clearFolder(PHOTO_BUCKET, userId);
}

async function clearFolder(bucketId: string, userId: string): Promise<void> {
  const bucket = db().storage.from(bucketId);
  for (;;) {
    const { data, error } = await bucket.list(userId, { limit: 100 });
    if (error) throw new DbError(`Storage list failed: ${error.message}`);
    if (!data || data.length === 0) return;
    const { error: removeError } = await bucket.remove(data.map((f) => `${userId}/${f.name}`));
    if (removeError) throw new DbError(`Storage delete failed: ${removeError.message}`);
  }
}
