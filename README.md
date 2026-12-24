# Openly

**Openly** gathers international and national volunteering opportunities (Erasmus+, SALTO-Youth,
European Solidarity Corps, UN Volunteers, national programs) in one place. This repo holds:

- **Landing page** at `/` (Azerbaijani, with EN toggle) that leads to sign-up and log-in.
- **Web app** at `/app`: sign up / log in, pick interests, browse and filter opportunities, save
  them and track application status (unlimited, free).
- **Admin panel** at `/admin`: add, edit, publish/hide and delete opportunities.

Stack: React 18 + TypeScript + Vite 8 + Tailwind CSS 4 + React Router 7, Supabase for auth and data.

See [Architecture](docs/architecture.md) and [Security rollout](docs/security-rollout.md).

## Veb-scraping və könüllülük mənbələri

**[scrape.py](scrape.py)** — əsas giriş.
**[46 mənbənin siyahısı](scraper/SOURCES.md)** — 23 beynəlxalq və 23 yerli.
Mənbə qaydaları **[scraper/sources/catalog.json](scraper/sources/catalog.json)**
faylındadır; [istifadə təlimatı](scraper/README.md) rejimləri və hesabatları izah edir.

```bash
python3 scrape.py --list-sources
python3 scrape.py --scope local --dry-run --limit 3
python3 scrape.py --scope global --dry-run --limit 3
```

Azərbaycan uyğunluğu, son tarix və dublikat yoxlamaları AI-dən əvvəldir.
Standart rejim token sərf etmir. Bloklanan mənbələr, ümumi proqram səhifələri
və təsdiq tələb edən elanlar ayrıca hesabatlara gedir.

Hakatonlar üçün ayrıca [hakaton scraper rejimi](scraper/hackathons/README.md) var:

```bash
python3 scrape.py --category hackathons --source all --dry-run --limit 3
```

## Run locally

Use Node.js 22.12 or newer within the Node 22 release line (`.nvmrc` pins the tested version).

```bash
npm install
npm run dev        # http://localhost:5173
npm run build      # type-check + production build into dist/
npm run preview    # serve the build
```

During development, without Supabase credentials the app runs on an **in-browser demo backend**
(`src/app/backend/demoBackend.ts`): accounts and data live in `localStorage`, it comes with sample
opportunities, and the demo admin, regular and student accounts are available on the login page. A yellow banner shows while
demo mode is on. Production builds require valid public Supabase configuration;
set `VITE_ENABLE_DEMO=true` explicitly for a demo build. Never enter real passwords
into the browser-only demo.

## Connect the app to Supabase

1. Create a project at [supabase.com](https://supabase.com).
2. SQL Editor → run [`supabase/app.sql`](supabase/app.sql). It creates `profiles`,
   `opportunities` and `saved_opportunities` with row-level security, a sign-up trigger that
   creates the profile. Opportunity tracking is unlimited.
3. Copy `.env.example` to `.env` and set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`
   (Project Settings → API). Restart `npm run dev`. Set the same variables on your host.
4. Authentication → URL Configuration: set **Site URL** to `https://www.openlyapply.com` and add
   `https://www.openlyapply.com/**`, `https://openlyapply.com/**` and `http://localhost:5173/**`
   to the redirect URLs (used by the confirmation email link).
5. Register in the app, then make yourself admin in the SQL Editor:
   `update public.profiles set is_admin = true where email = 'you@example.com';`

## Free AI assistant

Every regular account gets two extra tabs on every opportunity page (`/o/<id>?tab=letter|review`),
all accounts get 10 AI uses per day:

- **Motivation letter assistant** — the AI first asks 4–6 questions tailored to the opportunity
  and the user's profile, then builds a draft *only* from the answers (placeholders in
  `[brackets]` instead of invented facts); the user rewrites it in their own voice.
- **Application review** — paste a letter or CV and get a 1–10 fit score, strengths, concrete
  issues (quote → problem → suggestion) and what the committee will look for.

Plus rule-based **smart matching** in the list (fit %, "best match" sort, "N new opportunities
for you"), see `src/app/match.ts`.

The AI runs in the Supabase Edge Function `supabase/functions/ai` and calls Google Gemini
(`gemini-3.1-flash-lite` by default, thinking set to minimal: $0.25 / $1.50 per 1M tokens,
roughly $1–2 per 1000 requests; `gemini-2.5-flash-lite` is no longer open to new API users). It checks that the caller is signed in. All accounts get 10 uses a day shared by question generation, drafts, reviews and student advice. Every generation is limited to 6 requests a minute per regular user. Quotas are reserved atomically in the database. The API key never reaches the browser. **Until the key is set, the
tabs are visible but disabled with a "coming soon" note.**

Setup:
1. Re-run `supabase/app.sql` (adds `profiles.about`, quota tables and `reserve_ai_request`).
2. Create an API key in Google AI Studio (aistudio.google.com → Get API key; enable billing for
   the paid tier) and set it as a function secret:
   `supabase secrets set GEMINI_API_KEY=...` (or Dashboard → Edge Functions → Secrets).
   Optional: `GEMINI_MODEL` to use another model.
3. Deploy: add the `SUPABASE_ACCESS_TOKEN` repository secret (a scoped token from
   supabase.com/dashboard/account/tokens with `edge_functions` read and write and `projects_read`),
   then run Actions → Server functions. After that every change in `supabase/functions/` goes online by
   itself. By hand: `supabase functions deploy ai account`.

The `ai` function also answers the app's chat (`action: 'chat'`), from the openings the person can see.
The `account` function deletes the account of the person who asks, with their photos.

Type-check locally: `deno check supabase/functions/ai/index.ts supabase/functions/account/index.ts`.
Security tests: `npm run test:security` (run `npm run build` first).
Existing installations also need the [security migration](supabase/migrations/20261012160713_security_hardening.sql) and a full Edge Function redeploy.

## Free student section

Student accounts are a separate account type (`profiles.account_type = 'student'`), picked with
the **Regular | Student** switch on `/login` and `/register` (`?as=student`; the old
`/student/login` and `/student/register` links redirect there). The type is fixed at sign-up;
only an admin can change it (Admin → Users). A student account only sees `/student` and is
redirected there from every regular page; a regular account is redirected away from `/student`.
Admins see both. Google sign-in works on both tabs; Google can't pass the account type, so from the
Student tab it returns to `/login?as=student&claim=student` and the app calls
`claim_student_account()`, which turns a brand-new (15 min), free, regular account into a student
account. Existing accounts keep their type. Account types select the section; both sections are free. The student section has its own shell. It includes
scholarships, universities (fields, tuition, application fees, requirements), a 16-step
study-abroad roadmap (progress saved in `profiles.roadmap`) and a planner that matches
universities to the user's level, field, IELTS score and budget, with a shortlist that adds up
application fees and first-year costs.

The catalogue lives only in the database (`scholarships`, `universities`), readable by
Student accounts and admins through RLS (`is_student()`); other users see a preview with counts
(`student_catalog_counts()`). Setup: re-run `supabase/app.sql`, then run
`supabase/seed-student.sql` (safe to re-run; rows are matched by name). Fees and deadlines are estimates researched in September 2026 — review them each
year.

## Personalisation

`profiles.prefs` (jsonb, see `UserPrefs` in `src/app/types.ts`) holds year of birth, occupation,
school, field, LinkedIn, languages with CEFR level, skills, past experience, preferred types,
duration, funded only, passport, destination countries and the profile colour. Re-run
`supabase/app.sql` to add the column.

- **Profile** (`/app/profile`): the person at a glance, with a small form for each part, achievements and a map of the
  countries they have been to. Notes, wishes and settings (with account deletion) are at `?tab=notes`, `match`, `settings`.
- **Matching** (`src/app/match.ts`) and the chat's recommendations use the preferences and the usual age
  limits (`src/app/personal.ts`: youth exchanges 13–30, ESC 18–30, courses 18+); the opportunity
  page shows the age hint.
- **CV** (`/app/cv`): a one-page volunteer CV from the profile; "Save as PDF" prints it.
- **Home** (`/app/home`): the next step for the nearest deadline, what closes on which day, the map, the test, notes.
- **Chat** (`/app/chat`, open to guests): `src/app/chat/templates.ts` answers from the current list, with different words
  each time; only questions no template fits go to the AI. The Android app has the same templates (`mobile/lib/data/chat.dart`),
  and `tests/chat-templates.test.mjs` asks both the same questions.
- **Local programmes** (`/programs`): volunteering in Azerbaijan, with the minimum requirements, documents and steps of each.
  They are kept in one file, `src/content/local-programs.json`; the site and the app show it. When it changes on the
  production branch, `.github/workflows/local-programs.yml` runs `scraper/local_programs.py`, which gives every programme that
  takes applications an opening in `public.opportunities`, and closes the opening of one that stopped. `status` is `open`
  (with a `deadline`), `rolling` (always), `check` (a way to apply, but nobody confirms that people are taken now) or `closed`
  (with a `season`); only the first two get an opening. Check a change with
  `python -m unittest scraper.tests.test_local_programs` and run `node mobile/tool/content.mjs` for the app.
- **No deadline**: programmes that always take applications have the deadline `2099-12-31` (`OPEN_ENDED` in `src/app/util.ts`),
  shown as “Daimi qəbul”. Admins tick a box for it.
- **Test** (`/test`): “Sən hansı könüllüsən?”, `src/content/quiz.ts`. `/test` and `/programs` have their own link previews (made by `vite.config.ts`).
- **Stories** (`src/app/story/`): 1080 × 1920 pictures for Instagram about an opportunity, an application, a test result or
  the travel map, drawn in the browser.
- **AI** (`/app/ai`): status and quick access to the letter / review tools; the edge function
  also reads `prefs`.
- Accepted opportunities get a trip checklist (info pack, visa, insurance, tickets, Youthpass).
- **Notes**: private sticky notes (`notes` table, owner-only RLS, max 100) under Profile → My
  notes and on the home page.
- **Map** (`/app/map`): Leaflet moves it, but the shapes are our own (`mobile/assets/world.json`, `src/lib/world.ts`), so no
  map service is asked for anything. Pins stand at the centres in `src/app/geo.ts`.

## Email notifications

`jobs/notify.mjs` runs daily from GitHub Actions (`.github/workflows/notify.yml`, 08:00 Baku):

- **New-opportunities digest** — opportunities published since the user's last digest that match
  their interests, linking to `/app/o/<id>`. Every day for all regular accounts.
- **Deadline reminders** (free) — saved (not yet applied) opportunities closing in 7, 3 or 1 days.

Users can switch either off under Profile → Email notifications. Every email sent is recorded in
`email_log`, so re-running the job never sends twice.

Setup: re-run `supabase/app.sql`, then add these repository secrets (Settings → Secrets and
variables → Actions): `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `RESEND_API_KEY`,
`MAIL_FROM` (e.g. `Openly <noreply@openlyapply.com>`). The job uses the Resend API when
`RESEND_API_KEY` is present. SMTP variables (`SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`)
remain supported as a fallback. Test with
Actions → Email notifications → Run workflow (dry run is on by default). Locally:
`npm run notify -- --dry-run`. Planning logic tests: `npm run test:jobs`.

Auth email designs (confirm sign-up, reset password) are in `supabase/email-templates/`; paste
them into Supabase → Authentication → Email Templates. To deliver these auth emails through
Resend, configure Supabase → Authentication → SMTP Settings with host `smtp.resend.com`,
port `465` (SSL) or `587` (TLS), username `resend`, password equal to `RESEND_API_KEY`,
and a `MAIL_FROM` address from a verified Resend domain. This is configuration outside the
frontend; never put the Resend key in a `VITE_*` variable.

## Deploy

Any static host works. Vercel/Netlify: build command `npm run build`, output directory `dist`.
`vercel.json` rewrites app routes (`/app`, `/login`, …) to `index.html`; on Netlify add a
`_redirects` file with `/* /index.html 200`.
The canonical URL and `og:url`/`og:image` in `index.html` point to `https://www.openlyapply.com`.

## Customize

- **Brand name, free plan limit:** `src/config.ts`
  (also update the hard-coded name in the `index.html` meta tags and `public/og-image.png`).
- **Openly logo:** `Logo` in `src/components/Icons.tsx`; files in `public/brand/`, app icons in `public/icons/`.
- **Program logos:** official ones only, in `public/logos/` and `src/lib/programs.ts`; without one the name is shown.
- **All copy (AZ + EN):** `src/i18n.ts`.
- **Colors:** `src/styles/theme.css`, after Booking.com: navy band, bright blue (`brand`) = what can be pressed or is
  selected, yellow = a deadline within a week and the chosen country on a map, green = costs covered.
  Hues of programme kinds and topics: `src/lib/kinds.ts`.
- **Font:** Onest, bundled from `@fontsource-variable/onest` (all Azerbaijani letters; nothing loads from Google).
- **Opportunity lists:** every list uses `src/app/OpportunityRow.tsx`, so a change there applies everywhere.
- **Phones:** the same five sections as in the Android app (`src/app/TabBar.tsx`); the rest is on `/app/menu`.

## Structure

```
src/
  main.tsx              bootstrap and shared providers
  routes/AppRoutes.tsx  routes, lazy pages and guards
  styles/theme.css      colours, fonts and design tokens
  App.tsx               landing page composition
  LangProvider.tsx      site-wide AZ/EN state
  i18n.ts               landing AZ/EN dictionaries
  config.ts             brand and contact configuration
  components/           landing sections, top bar and menu
  lib/                  programs list, Supabase client
  app/
    backend/            Backend interface + Supabase and demo implementations
    pages/              auth, opportunities, detail, tracker, profile, admin
    AppLayout.tsx       app shell + auth/admin route guards
    text.ts             app AZ/EN strings
supabase/app.sql        app tables, RLS, triggers
```

## Free access deployment

All platform features are free, including the student section, tracking, filters,
smart matching, daily digests and deadline reminders. Every account has a shared
limit of 10 AI generations per UTC day. Legacy plan values are retained for data
compatibility and no longer control paid access; activation notices and emails
are retired.

For an existing database, apply
`supabase/migrations/20261018125836_free_platform.sql`, then deploy the updated
`supabase/functions/ai` Edge Function and frontend together. Fresh databases use
`supabase/app.sql`. Keep the updated email job in sync with this release.

## Hackathon admin preview

Admins are asked to choose **Volunteering**, **Hackathons**, or **Both** on their
next visit to the app home. The selection is saved in `profiles.prefs.discovery_mode`
and can be changed using the interests link above the page. Other accounts retain
the existing experience. Hackathon pages, editor routes and database policies all
require an admin account.

- `/app/discover`: choose a discovery mode.
- `/app/hackathons`: search by title/organiser/technology, filter by format,
  experience level and technology, and view saved/closed events.
- `/app/hackathons/:id`: team requirements, prizes, dates, eligibility, official
  registration link and personal preparation stage.
- `/admin/hackathons/new` and `/admin/hackathons/:id/edit`: create, edit or publish
  an event. Events can be deleted from their detail page.

Apply `supabase/migrations/20261015165208_admin_hackathon_preview.sql` to an existing
database, or use `supabase/app.sql` for setup. The migration has been applied to
Openly-Apply. No public launch or real event content is included. Demo mode stores
hackathons locally, without external registrations or emails.

Validation: `npm run build` and `npm run test:security`. Browser verification covered
all three discovery modes, create/edit/delete, persistent preparation stages,
non-admin redirects, dark mode, and widths of 320, 768, 1024 and 1440 pixels.

## Community and following

Signed-in regular members and admins can open **Community** at `/app/community`;
student members use `/student/community`. Both sections share the same community.
The desktop navigation, regular mobile tabs and account profile pages link to it.

Members explicitly create a community profile before appearing in discovery or
following anyone. They choose a display name, short bio, volunteer/organization
category and whether to share their account photo. Organization is a self-selected
category, not a verification badge. Only these fields and follow connections are
visible to other signed-in members; private account profiles, emails, applications
and notes remain separate. Existing accounts are not automatically published.

Discovery includes name search, category filters and pages of 24 profiles. Each
community profile has follower/following lists, counts and a reversible follow
button. Deleting a community profile removes all its incoming and outgoing follow
connections without deleting the account. Demo mode persists the same flow in
localStorage.

For an existing database, apply
`supabase/migrations/20261019113218_social_following.sql` before deploying the
frontend. Fresh installs use the updated `supabase/app.sql`. No additional API
keys or Edge Functions are required. The migration adds `social_profiles`,
`profile_follows`, an invoker-security view and an invoker-security search function;
RLS restricts profile writes and follow changes to their owners and blocks guests.

Validation: `npm run build` and `npm run test:security` (including executable
Postgres checks for opt-in privacy, impersonation, duplicate/self-follow, counts,
search, unfollow and cascade deletion). Local Chrome verification covered profile
creation, organization discovery, follow persistence after reload, follower lists,
search input focus, student access and deletion, plus widths of 320, 768, 1024 and
1440 pixels. This does not apply the migration to a hosted database or deploy the
frontend.
