-- CareerMate database layer (Report Section 4.7, Tables 4.2 - 4.11).
--
-- Naming: the data dictionary's camelCase fields use Postgres snake_case here
-- (userID -> user_id, createdAt -> created_at). Timestamps are timestamptz and
-- Array<String> fields are text[].
--
-- Access: Row Level Security is enabled on every table with NO policies, so the
-- mobile app (anon / authenticated roles) cannot read or write any table directly.
-- Only the backend Edge Function, using the service role, can access the data
-- (three-tier architecture, Report Section 4.2; NFR06).

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

-- USER (Table 4.2). One row per Supabase Auth account.
create table public.users (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  email      text not null unique,
  created_at timestamptz not null default now()
);

-- USER_PROFILE (Table 4.3). One profile per user.
create table public.user_profiles (
  profile_id          uuid primary key default gen_random_uuid(),
  user_id             uuid not null unique references public.users (user_id) on delete cascade,
  full_name           text not null default '',
  education           text not null default '',
  skills              text[] not null default '{}',
  experience          text not null default '',
  career_interests    text[] not null default '{}',
  preferred_job_roles text[] not null default '{}'
);

-- RESUME (Table 4.4). file_url is the Supabase Storage object path.
create table public.resumes (
  resume_id      uuid primary key default gen_random_uuid(),
  user_id        uuid not null references public.users (user_id) on delete cascade,
  file_name      text not null,
  file_url       text not null,
  extracted_text text not null default '',
  uploaded_at    timestamptz not null default now()
);
create index resumes_user_id_idx on public.resumes (user_id);

-- RESUME_ANALYSIS (Table 4.5).
create table public.resume_analyses (
  analysis_id  uuid primary key default gen_random_uuid(),
  resume_id    uuid not null references public.resumes (resume_id) on delete cascade,
  resume_score numeric(4, 1) not null check (resume_score between 0 and 100),
  strengths    text[] not null default '{}',
  weaknesses   text[] not null default '{}',
  suggestions  text[] not null default '{}',
  created_at   timestamptz not null default now()
);
create index resume_analyses_resume_id_idx on public.resume_analyses (resume_id);

-- COMPATIBILITY_RESULT (Table 4.6). matched_requirements is an addition used by
-- the Resume-Job Compatibility Algorithm (Section 4.9.2).
create table public.compatibility_results (
  compatibility_id     uuid primary key default gen_random_uuid(),
  resume_id            uuid not null references public.resumes (resume_id) on delete cascade,
  job_description      text not null,
  compatibility_score  numeric(4, 1) not null check (compatibility_score between 0 and 100),
  matched_skills       text[] not null default '{}',
  matched_requirements text[] not null default '{}',
  skill_gaps           text[] not null default '{}',
  suggestions          text[] not null default '{}',
  created_at           timestamptz not null default now()
);
create index compatibility_results_resume_id_idx on public.compatibility_results (resume_id);

-- JOB_RECOMMENDATION (Table 4.7). match_score and next_steps support the
-- "Best Match" labels and "Suggested next steps" in Section 4.8.5.
create table public.job_recommendations (
  recommendation_id uuid primary key default gen_random_uuid(),
  user_id           uuid not null references public.users (user_id) on delete cascade,
  job_role          text not null,
  reason            text not null,
  match_score       numeric(4, 1) not null check (match_score between 0 and 100),
  matching_skills   text[] not null default '{}',
  improvement_areas text[] not null default '{}',
  next_steps        text[] not null default '{}',
  created_at        timestamptz not null default now()
);
create index job_recommendations_user_id_idx on public.job_recommendations (user_id);

-- INTERVIEW_SESSION (Table 4.8).
create table public.interview_sessions (
  session_id    uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.users (user_id) on delete cascade,
  job_role      text not null,
  status        text not null default 'In Progress'
                check (status in ('In Progress', 'Completed', 'Cancelled')),
  overall_score numeric(4, 1) check (overall_score between 0 and 100),
  started_at    timestamptz not null default now(),
  completed_at  timestamptz
);
create index interview_sessions_user_id_idx on public.interview_sessions (user_id);

-- INTERVIEW_QUESTION (Table 4.9).
create table public.interview_questions (
  question_id     uuid primary key default gen_random_uuid(),
  session_id      uuid not null references public.interview_sessions (session_id) on delete cascade,
  question_text   text not null,
  sequence_number integer not null check (sequence_number >= 1),
  unique (session_id, sequence_number)
);

-- INTERVIEW_ANSWER (Table 4.10). One answer per question, enforced by UNIQUE.
create table public.interview_answers (
  answer_id    uuid primary key default gen_random_uuid(),
  question_id  uuid not null unique references public.interview_questions (question_id) on delete cascade,
  transcript   text not null,
  submitted_at timestamptz not null default now()
);

-- INTERVIEW_FEEDBACK (Table 4.11). One feedback record per answer.
create table public.interview_feedback (
  feedback_id  uuid primary key default gen_random_uuid(),
  answer_id    uuid not null unique references public.interview_answers (answer_id) on delete cascade,
  answer_score numeric(4, 1) not null check (answer_score between 0 and 100),
  strengths    text[] not null default '{}',
  weaknesses   text[] not null default '{}',
  suggestions  text[] not null default '{}'
);

-- ---------------------------------------------------------------------------
-- Row Level Security: enabled, no policies => no direct client access.
-- ---------------------------------------------------------------------------
alter table public.users                 enable row level security;
alter table public.user_profiles         enable row level security;
alter table public.resumes               enable row level security;
alter table public.resume_analyses       enable row level security;
alter table public.compatibility_results enable row level security;
alter table public.job_recommendations   enable row level security;
alter table public.interview_sessions    enable row level security;
alter table public.interview_questions   enable row level security;
alter table public.interview_answers     enable row level security;
alter table public.interview_feedback    enable row level security;

-- ---------------------------------------------------------------------------
-- Transactional helpers used by the backend (all-or-nothing writes).
-- ---------------------------------------------------------------------------

-- Creates an interview session and its questions together (Section 4.9.4).
create function public.create_interview_session(
  p_user_id uuid,
  p_job_role text,
  p_questions text[]
) returns uuid
language plpgsql
set search_path = ''
as $$
declare
  v_session_id uuid;
begin
  insert into public.interview_sessions (user_id, job_role)
  values (p_user_id, p_job_role)
  returning session_id into v_session_id;

  insert into public.interview_questions (session_id, question_text, sequence_number)
  select v_session_id, q.question_text, q.ordinality
  from unnest(p_questions) with ordinality as q (question_text, ordinality);

  return v_session_id;
end;
$$;

-- Saves an answer and its feedback together, only after the feedback is valid.
-- The UNIQUE constraint on interview_answers.question_id rejects a second answer.
create function public.save_interview_answer(
  p_question_id uuid,
  p_transcript text,
  p_answer_score numeric,
  p_strengths text[],
  p_weaknesses text[],
  p_suggestions text[]
) returns table (answer_id uuid, feedback_id uuid, submitted_at timestamptz)
language plpgsql
set search_path = ''
as $$
declare
  v_answer_id uuid;
  v_feedback_id uuid;
  v_submitted_at timestamptz;
begin
  insert into public.interview_answers (question_id, transcript)
  values (p_question_id, p_transcript)
  returning interview_answers.answer_id, interview_answers.submitted_at
  into v_answer_id, v_submitted_at;

  insert into public.interview_feedback (answer_id, answer_score, strengths, weaknesses, suggestions)
  values (v_answer_id, p_answer_score, p_strengths, p_weaknesses, p_suggestions)
  returning interview_feedback.feedback_id into v_feedback_id;

  return query select v_answer_id, v_feedback_id, v_submitted_at;
end;
$$;

-- Only the backend (service role) may call these functions.
revoke all on function public.create_interview_session(uuid, text, text[]) from public, anon, authenticated;
revoke all on function public.save_interview_answer(uuid, text, numeric, text[], text[], text[]) from public, anon, authenticated;
grant execute on function public.create_interview_session(uuid, text, text[]) to service_role;
grant execute on function public.save_interview_answer(uuid, text, numeric, text[], text[], text[]) to service_role;

-- ---------------------------------------------------------------------------
-- Storage: private bucket for uploaded PDF resumes (no policies => backend only).
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('resumes', 'resumes', false, 5242880, array['application/pdf'])
on conflict (id) do nothing;
