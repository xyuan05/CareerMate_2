import { LIMITS } from "../../_shared/config.ts";
import { db, getProfile, must, serialiseProfile } from "../../_shared/db.ts";
import { deleteAllUserFiles } from "../../_shared/storageService.ts";
import { optionalString, requireString, stringList } from "../../_shared/validation.ts";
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
  return serialiseProfile(await getProfile(uid), email);
};

/** FR05: view profile. */
export const getUserProfile: Handler = async ({ uid, email }) => serialiseProfile(await getProfile(uid), email);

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
  return serialiseProfile(saved, email);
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
