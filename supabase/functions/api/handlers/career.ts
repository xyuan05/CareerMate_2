import * as ai from "../../_shared/aiService.ts";
import { LIMITS } from "../../_shared/config.ts";
import {
  type CompatibilityRow,
  db,
  getOwnedResume,
  getProfile,
  must,
  type RecommendationRow,
  type ResumeRow,
  serialiseCompatibility,
  serialiseRecommendation,
} from "../../_shared/db.ts";
import { precondition } from "../../_shared/errors.ts";
import { countWords, requireId, validateJobDescription } from "../../_shared/validation.ts";
import type { Handler } from "../types.ts";

/** FR12 - FR15: Resume-Job Compatibility Assessment (Section 4.9.2). */
export const assessCompatibility: Handler = async ({ uid }, data) => {
  const resumeId = requireId(data.resumeId, "Resume");
  const jobDescription = validateJobDescription(data.jobDescription);
  const resume = await getOwnedResume(uid, resumeId);
  if (countWords(resume.extracted_text) < LIMITS.minResumeWords) {
    throw precondition(
      "The selected resume has no readable text. Please select or upload another resume.",
      "resume-unreadable",
    );
  }

  const output = await ai.assessCompatibility(resume.extracted_text, jobDescription);
  const row = must(
    await db().from("compatibility_results").insert({
      resume_id: resume.resume_id,
      job_description: jobDescription,
      compatibility_score: output.compatibilityScore,
      matched_skills: output.matchedSkills,
      matched_requirements: output.matchedRequirements,
      skill_gaps: output.skillGaps,
      suggestions: output.suggestions,
    }).select().single(),
  ) as CompatibilityRow;
  return serialiseCompatibility(row, resume.file_name);
};

/** FR16: Job-Role Recommendation (Section 4.9.3). */
export const generateRecommendations: Handler = async ({ uid }) => {
  const profile = await getProfile(uid);
  const latestResume = must(
    await db().from("resumes").select("*").eq("user_id", uid).order("uploaded_at", { ascending: false }).limit(1)
      .maybeSingle(),
  ) as ResumeRow | null;

  // Sufficient information = a resume, or a profile with skills plus education/experience.
  const hasResume = !!latestResume;
  const hasProfile = !!profile && profile.skills.length > 0 &&
    (profile.education.length > 0 || profile.experience.length > 0);
  if (!hasResume && !hasProfile) {
    throw precondition(
      "CareerMate needs more information to recommend job roles. Please complete your profile " +
        "(skills and education or experience) or upload a resume.",
      "insufficient-profile",
      { missingProfile: !hasProfile, missingResume: !hasResume },
    );
  }

  const output = await ai.recommendJobRoles(
    {
      education: profile?.education ?? "",
      skills: profile?.skills ?? [],
      experience: profile?.experience ?? "",
      careerInterests: profile?.career_interests ?? [],
      preferredJobRoles: profile?.preferred_job_roles ?? [],
    },
    latestResume?.extracted_text ?? "",
  );

  // One insert = one transaction; all recommendations share the same created_at.
  const createdAt = new Date().toISOString();
  const rows = must(
    await db().from("job_recommendations").insert(
      output.map((r) => ({
        user_id: uid,
        job_role: r.jobRole,
        reason: r.reason,
        match_score: r.matchScore,
        matching_skills: r.matchingSkills,
        improvement_areas: r.improvementAreas,
        next_steps: r.nextSteps,
        created_at: createdAt,
      })),
    ).select(),
  ) as RecommendationRow[];
  return rows.sort((a, b) => Number(b.match_score) - Number(a.match_score)).map(serialiseRecommendation);
};
