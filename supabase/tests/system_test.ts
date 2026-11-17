/**
 * CareerMate end-to-end system test (Report Section 2.6.3).
 *
 * Runs the backend Edge Function code locally against the REAL Supabase project
 * (Postgres, Auth, Storage) with a stand-in for the OpenAI API, so results are
 * repeatable and no AI credits are used. Creates two test users and deletes them.
 *
 * Needs supabase/.env.test (never commit it):
 *   SUPABASE_URL=https://<ref>.supabase.co
 *   SUPABASE_PUBLISHABLE_KEY=<publishable or anon key>
 *   SUPABASE_SERVICE_ROLE_KEY=<service_role key>
 *
 * Run from the project root:
 *   deno run --allow-net --allow-env --allow-read --config supabase/functions/api/deno.json supabase/tests/system_test.ts
 */
import { createClient } from "@supabase/supabase-js";

// ---- environment -----------------------------------------------------------
const envText = await Deno.readTextFile(new URL("../.env.test", import.meta.url));
for (const line of envText.split(/\r?\n/)) {
  const m = line.match(/^\s*([A-Z_]+)\s*=\s*(.*?)\s*$/);
  if (m) Deno.env.set(m[1], m[2].replace(/^["']|["']$/g, ""));
}
for (const key of ["SUPABASE_URL", "SUPABASE_PUBLISHABLE_KEY", "SUPABASE_SERVICE_ROLE_KEY"]) {
  if (!Deno.env.get(key)) throw new Error(`${key} is missing from supabase/.env.test`);
}
Deno.env.set("OPENAI_API_KEY", "test-key");
Deno.env.set("OPENAI_BASE_URL", "http://127.0.0.1:4010/v1");

const { handle } = await import("../functions/api/index.ts");

const URL_ = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(URL_, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});
const anonClient = () =>
  createClient(URL_, Deno.env.get("SUPABASE_PUBLISHABLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

// ---- stand-in for the OpenAI API ------------------------------------------
let questionCounter = 0;
function chatReply(system: string, user: string): unknown {
  if (user.includes("TRIGGER_INVALID")) return { unexpected: true };
  if (system.includes("Evaluate the resume")) {
    return {
      resumeScore: 74,
      strengths: ["Clear education section", "Relevant Flutter project"],
      weaknesses: ["Few quantified achievements"],
      suggestions: ["Add metrics to project bullet points", "Add a skills summary"],
    };
  }
  if (system.includes("Compare the resume")) {
    return {
      compatibilityScore: 68,
      matchedSkills: ["Flutter", "SQL"],
      matchedRequirements: ["Degree in Software Engineering"],
      skillGaps: ["Docker"],
      suggestions: ["Learn Docker basics", "Mention Git usage"],
    };
  }
  if (system.includes("Recommend 4 to 5")) {
    const rec = (jobRole: string, matchScore: number) => ({
      jobRole,
      reason: `Your background fits ${jobRole}.`,
      matchScore,
      matchingSkills: ["Flutter"],
      improvementAreas: ["Testing"],
      nextSteps: ["Build a portfolio app"],
    });
    return {
      recommendations: [
        rec("Mobile Developer", 82),
        rec("Software Engineer", 88),
        rec("QA Engineer", 60),
        rec("Data Analyst", 55),
      ],
    };
  }
  if (system.includes("Generate exactly")) {
    questionCounter++;
    return { questions: [1, 2, 3, 4, 5].map((i) => `Mock question ${questionCounter}.${i}?`) };
  }
  if (system.includes("spoken interview answer")) {
    return {
      answerScore: user.includes("excellent") ? 85 : 60,
      strengths: ["Relevant example"],
      weaknesses: ["Could be more structured"],
      suggestions: ["Use the STAR method"],
    };
  }
  return {};
}

const mock = Deno.serve({ port: 4010, hostname: "127.0.0.1", onListen: () => {} }, async (req) => {
  if (req.headers.get("authorization") !== "Bearer test-key") return new Response("{}", { status: 401 });
  const url = new URL(req.url);
  if (url.pathname === "/v1/chat/completions") {
    const body = await req.json();
    const reply = chatReply(body.messages[0].content, body.messages[1].content);
    return Response.json({ choices: [{ message: { content: JSON.stringify(reply) } }] });
  }
  if (url.pathname === "/v1/audio/transcriptions") {
    const form = await req.formData();
    const file = form.get("file") as File;
    const bytes = new Uint8Array(await file.arrayBuffer());
    const silent = new TextDecoder().decode(bytes.slice(0, 12)) === "SILENT_AUDIO";
    return Response.json({ text: silent ? "" : "I led a team project and delivered an excellent result for our users" });
  }
  return new Response("{}", { status: 404 });
});

// ---- helpers --------------------------------------------------------------
let passed = 0;
let failed = 0;
async function step(name: string, fn: () => Promise<void>) {
  try {
    await fn();
    passed++;
    console.log(`  ✔ ${name}`);
  } catch (err) {
    failed++;
    console.log(`  ✖ ${name}\n    ${err instanceof Error ? err.stack : err}`);
  }
}

function assert(cond: unknown, message = "assertion failed"): asserts cond {
  if (!cond) throw new Error(message);
}
function equal(actual: unknown, expected: unknown, message = "") {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) throw new Error(`${message} expected ${e}, got ${a}`);
}

class CallError extends Error {
  constructor(readonly status: number, readonly code: string, readonly reason: string, message: string) {
    super(message);
  }
}

// deno-lint-ignore no-explicit-any
async function call(token: string | null, action: string, data: unknown = {}): Promise<any> {
  const res = await handle(
    new Request("http://local/api", {
      method: "POST",
      headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
      body: JSON.stringify({ action, data }),
    }),
  );
  const body = await res.json();
  if (body.error) throw new CallError(res.status, body.error.code, body.error.reason, `${action}: ${body.error.message}`);
  return body.result;
}

async function expectError(p: Promise<unknown>, code: string, reason?: string) {
  try {
    await p;
  } catch (e) {
    assert(e instanceof CallError, String(e));
    equal(e.code, code, e.message);
    if (reason) equal(e.reason, reason, e.message);
    return;
  }
  throw new Error(`expected ${code}`);
}

function buildPdf(lines: string[]): string {
  const content = "BT /F1 12 Tf 72 720 Td 14 TL " + lines.map((l) => `(${l}) Tj T*`).join(" ") + " ET";
  const objects = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
    `<< /Length ${content.length} >>\nstream\n${content}\nendstream`,
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
  ];
  let pdf = "%PDF-1.4\n";
  const offsets: number[] = [];
  objects.forEach((o, i) => {
    offsets.push(pdf.length);
    pdf += `${i + 1} 0 obj\n${o}\nendobj\n`;
  });
  const x = pdf.length;
  pdf += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  offsets.forEach((o) => (pdf += `${String(o).padStart(10, "0")} 00000 n \n`));
  pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${x}\n%%EOF`;
  return btoa(pdf);
}

const b64 = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes));

const RESUME = buildPdf([
  "Jane Tan - Fresh Graduate",
  "Education: Bachelor of Software Engineering, TAR UMT 2026",
  "Skills: Flutter, Dart, SQL, Supabase, Git, teamwork and communication",
  "Experience: Software engineering intern at a fintech company for six months",
  "Projects: Built a Flutter mobile app used by 500 students to book study rooms",
  "Achievements: Dean's list, hackathon finalist, led a team of four developers",
]);
const JD =
  "Junior Mobile Developer\nRequirements: Degree in Software Engineering, Flutter, SQL, Docker, Git.\nResponsibilities: build and test mobile apps.";

// ---- test users -------------------------------------------------------------
const stamp = Date.now();
const PASSWORD = "career2026test";
async function createUser(label: string) {
  const email = `careermate.test.${label}.${stamp}@example.com`;
  const { data, error } = await admin.auth.admin.createUser({ email, password: PASSWORD, email_confirm: true });
  if (error) throw error;
  const client = anonClient();
  const signIn = await client.auth.signInWithPassword({ email, password: PASSWORD });
  if (signIn.error) throw signIn.error;
  return { uid: data.user.id, email, token: signIn.data.session!.access_token, client };
}

console.log("CareerMate end-to-end system test (Supabase)");
const a = await createUser("jane");
const b = await createUser("other");
// deno-lint-ignore no-explicit-any
let resumeId = "", sessionId = "", analysisId = "", recId = "", questions: any[] = [];

try {
  await step("unauthenticated calls are rejected (NFR05)", async () => {
    await expectError(call(null, "listResumes"), "unauthenticated");
    await expectError(call("not-a-real-token", "listResumes"), "unauthenticated");
  });

  await step("initialiseAccount creates USER + USER_PROFILE and is idempotent (FR01)", async () => {
    const p = await call(a.token, "initialiseAccount", { fullName: "Jane Tan" });
    equal(p.fullName, "Jane Tan");
    const again = await call(a.token, "initialiseAccount", { fullName: "Other" });
    equal(again.fullName, "Jane Tan");
    await call(b.token, "initialiseAccount", { fullName: "Other User" });
  });

  await step("recommendations require sufficient profile information (Section 4.9.3)", () =>
    expectError(call(a.token, "generateRecommendations"), "failed-precondition", "insufficient-profile"));

  await step("updateUserProfile validates and saves (FR05)", async () => {
    await expectError(call(a.token, "updateUserProfile", { fullName: "" }), "invalid-argument");
    const p = await call(a.token, "updateUserProfile", {
      fullName: "Jane Tan",
      education: "BSc Software Engineering",
      skills: ["Flutter", "flutter", "SQL"],
      experience: "Intern",
      careerInterests: ["Mobile"],
      preferredJobRoles: ["Software Engineer"],
    });
    equal(p.skills, ["Flutter", "SQL"]);
  });

  await step("uploadResume rejects non-PDF content (FR07)", () =>
    expectError(
      call(a.token, "uploadResume", { fileName: "cv.pdf", contentBase64: btoa("hello world") }),
      "invalid-argument",
      "invalid-file-type",
    ));

  await step("uploadResume rejects unreadable PDFs (FR08)", () =>
    expectError(
      call(a.token, "uploadResume", { fileName: "scan.pdf", contentBase64: buildPdf(["Hi"]) }),
      "invalid-argument",
      "resume-unreadable",
    ));

  await step("uploadResume stores the PDF and extracted text (FR06, FR08)", async () => {
    const r = await call(a.token, "uploadResume", { fileName: "Jane_CV.pdf", contentBase64: RESUME });
    resumeId = r.resumeID;
    assert(r.wordCount >= 30, `wordCount ${r.wordCount}`);
    equal((await call(a.token, "listResumes")).length, 1);
    const { data } = await admin.storage.from("resumes").list(a.uid);
    equal(data?.length, 1, "files in storage");
  });

  await step("analyseResume returns a validated, saved analysis (FR09 - FR11)", async () => {
    const r = await call(a.token, "analyseResume", { resumeId });
    analysisId = r.analysisID;
    equal(r.resumeScore, 74);
    equal(r.fileName, "Jane_CV.pdf");
    assert(r.suggestions.length > 0);
  });

  await step("other users cannot use or read this resume (NFR06)", async () => {
    await expectError(call(b.token, "analyseResume", { resumeId }), "permission-denied");
    await expectError(call(b.token, "getHistoryRecord", { type: "resumeAnalysis", id: analysisId }), "permission-denied");
    await expectError(call(b.token, "deleteResume", { resumeId }), "permission-denied");
  });

  await step("assessCompatibility validates the job description (FR12)", () =>
    expectError(
      call(a.token, "assessCompatibility", { resumeId, jobDescription: "Dev" }),
      "invalid-argument",
      "job-description-too-short",
    ));

  await step("invalid AI responses are rejected and reported as retryable (NFR11, NFR15)", async () => {
    await expectError(
      call(a.token, "assessCompatibility", { resumeId, jobDescription: JD + " TRIGGER_INVALID" }),
      "unavailable",
      "ai-invalid-response",
    );
    const { count } = await admin.from("compatibility_results").select("*", { count: "exact", head: true })
      .eq("resume_id", resumeId);
    equal(count, 0, "nothing saved");
  });

  await step("assessCompatibility returns score, matched requirements and gaps (FR13 - FR15)", async () => {
    const r = await call(a.token, "assessCompatibility", { resumeId, jobDescription: JD });
    equal(r.compatibilityScore, 68);
    equal(r.skillGaps, ["Docker"]);
    equal(r.matchedRequirements, ["Degree in Software Engineering"]);
  });

  await step("generateRecommendations saves sorted recommendations (FR16)", async () => {
    const r = await call(a.token, "generateRecommendations");
    equal(r.length, 4);
    equal(r[0].jobRole, "Software Engineer");
    recId = r[0].recommendationID;
  });

  await step("startInterview validates the role and creates an In Progress session (FR17, FR18)", async () => {
    await expectError(call(a.token, "startInterview", { jobRole: "<x>" }), "invalid-argument", "job-role-invalid");
    const r = await call(a.token, "startInterview", { jobRole: "Junior Mobile Developer" });
    sessionId = r.session.sessionID;
    questions = r.questions;
    equal(r.session.status, "In Progress");
    equal(questions.map((q) => q.sequenceNumber), [1, 2, 3, 4, 5]);
  });

  await step("transcribeAnswer converts audio and rejects silent recordings (FR20)", async () => {
    const audio = b64(new Uint8Array(4000).fill(7));
    const r = await call(a.token, "transcribeAnswer", { audioBase64: audio, mimeType: "audio/mp4" });
    assert(r.transcript.includes("team project"));
    const silent = new Uint8Array(4000);
    silent.set(new TextEncoder().encode("SILENT_AUDIO"));
    await expectError(
      call(a.token, "transcribeAnswer", { audioBase64: b64(silent), mimeType: "audio/mp4" }),
      "failed-precondition",
      "transcript-empty",
    );
  });

  await step("completeInterview refuses to finish before every question is answered", () =>
    expectError(call(a.token, "completeInterview", { sessionId }), "failed-precondition", "interview-incomplete"));

  await step("submitInterviewAnswer evaluates and saves answer + feedback (FR21, FR22)", async () => {
    for (const [i, q] of questions.entries()) {
      const transcript = i % 2 === 0 ? "An excellent structured answer with a result" : "A short ordinary answer here";
      const r = await call(a.token, "submitInterviewAnswer", { sessionId, questionId: q.questionID, transcript });
      equal(r.answer.questionID, q.questionID);
      assert(r.feedback.answerScore > 0);
    }
  });

  await step("a question cannot be answered twice", () =>
    expectError(
      call(a.token, "submitInterviewAnswer", {
        sessionId,
        questionId: questions[0].questionID,
        transcript: "again and again",
      }),
      "invalid-argument",
      "already-answered",
    ));

  await step("completeInterview calculates the overall score (Section 4.9.4)", async () => {
    const s = await call(a.token, "completeInterview", { sessionId });
    equal(s.status, "Completed");
    equal(s.overallScore, 75); // (85 * 3 + 60 * 2) / 5
    assert(s.completedAt);
  });

  await step("listHistory returns every result type, newest first (FR23)", async () => {
    const h = await call(a.token, "listHistory");
    // deno-lint-ignore no-explicit-any
    const types = [...new Set(h.map((x: any) => x.type))].sort();
    equal(types, ["compatibility", "interview", "recommendation", "resumeAnalysis"]);
    equal(h.length, 1 + 1 + 4 + 1);
    equal((await call(b.token, "listHistory")).length, 0);
  });

  await step("getHistoryRecord returns the full interview with answers and feedback", async () => {
    const d = await call(a.token, "getHistoryRecord", { type: "interview", id: sessionId });
    equal([d.questions.length, d.answers.length, d.feedback.length], [5, 5, 5]);
  });

  await step("cancelInterview marks an unfinished session as Cancelled", async () => {
    const r = await call(a.token, "startInterview", { jobRole: "Data Analyst" });
    await call(a.token, "cancelInterview", { sessionId: r.session.sessionID });
    const d = await call(a.token, "getHistoryRecord", { type: "interview", id: r.session.sessionID });
    equal(d.session.status, "Cancelled");
    await expectError(
      call(a.token, "submitInterviewAnswer", {
        sessionId: r.session.sessionID,
        questionId: r.questions[0].questionID,
        transcript: "late answer here",
      }),
      "failed-precondition",
      "session-closed",
    );
  });

  await step("the app cannot read or write tables directly (Row Level Security)", async () => {
    const read = await a.client.from("users").select("*");
    equal(read.data, [], "rows visible to the app");
    const write = await a.client.from("resumes").insert({
      user_id: a.uid,
      file_name: "x.pdf",
      file_url: "x",
    });
    assert(write.error, "direct insert should be refused");
    const file = await a.client.storage.from("resumes").list(a.uid);
    equal(file.data ?? [], [], "storage visible to the app");
  });

  await step("deleteHistoryRecord removes one result; interview delete cascades (FR24)", async () => {
    await call(a.token, "deleteHistoryRecord", { type: "recommendation", id: recId });
    const questionIds = questions.map((q) => q.questionID);
    await call(a.token, "deleteHistoryRecord", { type: "interview", id: sessionId });
    await expectError(call(a.token, "getHistoryRecord", { type: "interview", id: sessionId }), "not-found");
    const { count } = await admin.from("interview_answers").select("*", { count: "exact", head: true })
      .in("question_id", questionIds);
    equal(count, 0, "answers left after cascade");
  });

  await step("deleteResume removes the file and its analyses/compatibility results (FR24)", async () => {
    await call(a.token, "deleteResume", { resumeId });
    const h = await call(a.token, "listHistory");
    // deno-lint-ignore no-explicit-any
    assert(!h.some((x: any) => x.type === "resumeAnalysis" || x.type === "compatibility"));
    equal((await call(a.token, "listResumes")).length, 0);
    const { data } = await admin.storage.from("resumes").list(a.uid);
    equal(data?.length ?? 0, 0, "files left in storage");
  });

  await step("deleteAccount removes all data and the login (NFR09)", async () => {
    await call(b.token, "deleteAccount");
    await call(a.token, "deleteAccount");
    const signIn = await anonClient().auth.signInWithPassword({ email: a.email, password: PASSWORD });
    assert(signIn.error, "login should fail after deletion");
    const { count } = await admin.from("users").select("*", { count: "exact", head: true }).in("user_id", [a.uid, b.uid]);
    equal(count, 0, "user rows left");
  });
} finally {
  // Clean up if a step failed before the accounts were deleted.
  for (const u of [a, b]) {
    await admin.storage.from("resumes").list(u.uid).then(({ data }) =>
      data?.length ? admin.storage.from("resumes").remove(data.map((f) => `${u.uid}/${f.name}`)) : null
    );
    await admin.auth.admin.deleteUser(u.uid).catch(() => undefined);
  }
  await mock.shutdown();
}

console.log(`\n${passed} passed, ${failed} failed`);
if (failed) Deno.exit(1);
