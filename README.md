# CareerMate

AI-powered mobile career-preparation app for fresh graduates and final-year students
(BMCS3413 Project II). It follows the three-tier design in the project report, built on
Supabase.

## Architecture (Report Section 4.2)

```
Presentation layer   Flutter app (lib/)                 Supabase Auth + HTTPS POST (JSON) to the backend
        │
Application layer    Edge Function "api" (supabase/functions/api)
        │            validation, ownership checks, PDF text extraction, AI + STT calls
        ├── External services   OpenAI chat completions (AI Service), Whisper (Speech-to-Text)
        │
Database layer       Supabase Postgres (10 tables) + Supabase Storage (private "resumes" bucket)
```

- The app **never** reads or writes the database or storage directly. Every table has Row
  Level Security switched on with no policies, and the bucket has no policies, so only the
  backend (service role) can reach the data.
- The OpenAI API key is a Supabase **secret**, never put in the app (Section 4.10.1).
- Passwords are handled by Supabase Auth (NFR07); password reset is by email link (FR03).
- Recorded interview audio is transcribed in memory and never stored (Section 4.10.2).

### Mapping to the report

| Report element | Implementation |
|---|---|
| Class diagram: `AuthenticationService`, `CareerMateService`, `SpeechToTextService` | `lib/services/` |
| Class diagram: `AIService`, `DatabaseService`, `StorageService`, `SpeechToTextService` | `supabase/functions/_shared/` |
| Data dictionary (Tables 4.2–4.11) | `supabase/migrations/20261012000000_careermate_schema.sql` (snake_case columns, real foreign keys, `ON DELETE CASCADE`) |
| Algorithms 4.9.1–4.9.4 | `supabase/functions/api/handlers/{resume,career,interview}.ts` |
| UI design 4.8 | `lib/screens/` |

### Backend actions (`POST /functions/v1/api` with `{ "action": ..., "data": ... }`)

| Action | Requirement |
|---|---|
| `initialiseAccount`, `getUserProfile`, `updateUserProfile`, `deleteAccount` | FR01, FR05, NFR09 |
| `uploadResume`, `listResumes`, `deleteResume`, `analyseResume` | FR06–FR11, FR24 |
| `assessCompatibility` | FR12–FR15 |
| `generateRecommendations` | FR16 |
| `startInterview`, `transcribeAnswer`, `submitInterviewAnswer`, `completeInterview`, `cancelInterview` | FR17–FR22 |
| `listHistory`, `getHistoryRecord`, `deleteHistoryRecord` | FR23, FR24 |

## Supabase setup (one time)

1. **Create the project** at <https://supabase.com/dashboard> (region: Southeast Asia / Singapore).
2. **Create the tables and bucket:** open *SQL Editor*, paste the whole of
   `supabase/migrations/20261012000000_careermate_schema.sql` and click **Run**.
3. **Auth settings** (*Authentication → URL Configuration*): add
   `io.careermate.app://login-callback` to **Redirect URLs**.
   *Authentication → Sign In / Providers → Email*: switch **Confirm email** off, so new users
   are signed in straight after registering. Optional: minimum password length 8.
4. **Connect the app:** in `lib/core/constants/supabase_config.dart` set `url` and
   `publishableKey` (*Project Settings → API*). Never use the service_role key in the app.
5. **Deploy the backend** (from the project root):
   ```bash
   npx supabase login
   ```
   ```bash
   npx supabase functions deploy api --project-ref <your-project-ref> --use-api
   ```
6. **Store the OpenAI key as a secret** (it is never put in the app):
   ```bash
   npx supabase secrets set OPENAI_API_KEY=sk-... --project-ref <your-project-ref>
   ```
7. **Run the app:**
   ```bash
   flutter run
   ```

Free Supabase projects pause after about a week without activity: open the dashboard a few
days before a demo.

## Testing (Report Section 2.6)

```bash
flutter analyze
```

```bash
flutter test
```

Backend unit tests (Deno):

```bash
deno test --config supabase/functions/api/deno.json --allow-env --allow-read supabase/functions/tests/
```

End-to-end system test: runs the backend code against your real Supabase project with a
stand-in for OpenAI, creating and deleting two test users. Create `supabase/.env.test`
(git-ignored) with `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` and
`SUPABASE_SERVICE_ROLE_KEY`, then:

```bash
deno run --allow-net --allow-env --allow-read --config supabase/functions/api/deno.json supabase/tests/system_test.ts
```

## Project structure

```
lib/
  main.dart, app.dart          Supabase initialisation, routing (auth guard, password reset)
  core/                        theme, constants, validators, error mapping, shared widgets
  models/                      data-dictionary entities
  services/                    AuthenticationService, CareerMateService, SpeechToTextService
  providers/app_state.dart     shared state (Provider)
  screens/                     auth, home, profile, resume, compatibility, recommend, interview, history
supabase/
  migrations/                  database schema (tables, RLS, transactional functions, storage bucket)
  functions/api/               Edge Function entry point and action handlers
  functions/_shared/           AI, speech-to-text, database, storage, validation services
  functions/tests/             backend unit tests
  tests/system_test.ts         end-to-end system test
```
