/**
 * CareerMate backend service: the application layer of the three-tier architecture
 * (Report Section 4.2.2). The mobile app sends `POST { action, data }` with the user's
 * access token. Only this layer reads or writes the database and storage, and only this
 * layer calls the external AI and Speech-to-Text services.
 */
import { db } from "../_shared/db.ts";
import { AppError, invalidInput, toAppError, unauthenticated } from "../_shared/errors.ts";
import * as account from "./handlers/account.ts";
import * as career from "./handlers/career.ts";
import * as history from "./handlers/history.ts";
import * as interview from "./handlers/interview.ts";
import * as resume from "./handlers/resume.ts";
import type { Caller, Handler, Payload } from "./types.ts";

export const ACTIONS: Record<string, Handler> = {
  initialiseAccount: account.initialiseAccount,
  getUserProfile: account.getUserProfile,
  updateUserProfile: account.updateUserProfile,
  uploadProfilePhoto: account.uploadProfilePhoto,
  removeProfilePhoto: account.removeProfilePhoto,
  deleteAccount: account.deleteAccount,
  uploadResume: resume.uploadResume,
  listResumes: resume.listResumes,
  deleteResume: resume.deleteResume,
  analyseResume: resume.analyseResume,
  assessCompatibility: career.assessCompatibility,
  generateRecommendations: career.generateRecommendations,
  startInterview: interview.startInterview,
  transcribeAnswer: interview.transcribeAnswer,
  submitInterviewAnswer: interview.submitInterviewAnswer,
  completeInterview: interview.completeInterview,
  cancelInterview: interview.cancelInterview,
  listHistory: history.listHistory,
  getHistoryRecord: history.getHistoryRecord,
  deleteHistoryRecord: history.deleteHistoryRecord,
};

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

/** Authentication check applied to every request (NFR05). */
async function authenticate(req: Request): Promise<Caller> {
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) throw unauthenticated();
  const { data, error } = await db().auth.getUser(token);
  if (error || !data.user) throw unauthenticated();
  return { uid: data.user.id, email: data.user.email ?? null };
}

export async function handle(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  let action = "unknown";
  try {
    if (req.method !== "POST") throw new AppError(405, "invalid-argument", "Use POST.", "method-not-allowed");
    const body = await req.json().catch(() => {
      throw invalidInput("The request body must be JSON.");
    }) as { action?: unknown; data?: unknown };
    action = typeof body.action === "string" ? body.action : "unknown";
    const handler = ACTIONS[action];
    if (!handler) throw invalidInput(`Unknown action: ${action}`, "unknown-action");

    const caller = await authenticate(req);
    const data: Payload = typeof body.data === "object" && body.data !== null && !Array.isArray(body.data)
      ? body.data as Payload
      : {};
    return json({ result: await handler(caller, data) });
  } catch (err) {
    const appError = toAppError(err, action);
    return json(appError.toBody(), appError.status);
  }
}

if (import.meta.main) Deno.serve(handle);
