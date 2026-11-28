import { LIMITS } from "../../_shared/config.ts";
import { db, getProfile, must, type ProfileRow, serialiseProfile } from "../../_shared/db.ts";
import { notFound } from "../../_shared/errors.ts";
import * as storage from "../../_shared/storageService.ts";
import { deleteAllUserFiles } from "../../_shared/storageService.ts";
import { optionalString, requireString, stringList, validatePhotoUpload } from "../../_shared/validation.ts";
import type { Handler } from "../types.ts";

/**
 * Creates the USER and USER_PROFILE rows after registration (FR01). Idempotent, so the
 * app calls it after every sign-in to load the profile.
 */
export const initialiseAccount: Handler = async ({ uid, email }, data) => {
  const fullName = optionalString(data.fullName, "Full name", 100);
  must(
    await db().from("users").upsert({ user_id: uid, email: email ?? "" }, {
      onConflict: "user_id",
      ignoreDuplicates: true,
    }),
  );
  must(
    await db().from("user_profiles").upsert({ user_id: uid, full_name: fullName }, {
      onConflict: "user_id",
      ignoreDuplicates: true,
    }),
  );
  return profileJson(await getProfile(uid), email);
};

/** FR05: view profile. */
export const getUserProfile: Handler = async ({ uid, email }) => profileJson(await getProfile(uid), email);

/** FR05: update profile. Only the fields needed for career preparation are stored (NFR08). */
export const updateUserProfile: Handler = async ({ uid, email }, data) => {
  const profile = {
    user_id: uid,
    full_name: requireString(data.fullName, "Full name", 100),
    education: optionalString(data.education, "Education", LIMITS.maxProfileTextChars),
    skills: stringList(data.skills, "Skills"),
    experience: optionalString(data.experience, "Experience", LIMITS.maxProfileTextChars),
    career_interests: stringList(data.careerInterests, "Career interests"),
    preferred_job_roles: stringList(data.preferredJobRoles, "Preferred job roles"),
  };
  const saved = must(
    await db().from("user_profiles").upsert(profile, { onConflict: "user_id" }).select().single(),
  );
  return profileJson(saved as unknown as ProfileRow, email);
};

/** The profile as the app reads it, with a short-lived link to the photo if there is one. */
async function profileJson(p: ProfileRow | null, email: string | null) {
  return serialiseProfile(p, email, await storage.profilePhotoUrl(p?.photo_path));
}

/** Uploads a new profile photo and replaces (then deletes) the previous one. */
export const uploadProfilePhoto: Handler = async ({ uid, email }, data) => {
  const photo = validatePhotoUpload(data.contentBase64, data.mimeType);
  const current = await getProfile(uid);
  if (!current) throw notFound("Your profile was not found. Please sign in again.");
  const path = await storage.uploadProfilePhoto(uid, photo.bytes, photo.mimeType, photo.extension);
  const result = await db().from("user_profiles").update({ photo_path: path }).eq("user_id", uid).select().single();
  if (result.error) {
    await storage.deleteProfilePhoto(path).catch(() => undefined);
  }
  const saved = must(result) as ProfileRow;
  if (current.photo_path && current.photo_path !== path) {
    await storage.deleteProfilePhoto(current.photo_path).catch(() => undefined);
  }
  return profileJson(saved, email);
};

/** Removes the profile photo. */
export const removeProfilePhoto: Handler = async ({ uid, email }) => {
  const current = await getProfile(uid);
  if (!current) throw notFound("Your profile was not found. Please sign in again.");
  const saved = must(
    await db().from("user_profiles").update({ photo_path: "" }).eq("user_id", uid).select().single(),
  ) as ProfileRow;
  if (current.photo_path) await storage.deleteProfilePhoto(current.photo_path).catch(() => undefined);
  return profileJson(saved, email);
};

/**
 * NFR09: permanently deletes the account. Deleting the auth user cascades through
 * every table (ON DELETE CASCADE); stored resume files are removed first.
 */
export const deleteAccount: Handler = async ({ uid }) => {
  await deleteAllUserFiles(uid);
  const { error } = await db().auth.admin.deleteUser(uid);
  if (error) throw new Error(`Auth user delete failed: ${error.message}`);
  return { deleted: true };
};
