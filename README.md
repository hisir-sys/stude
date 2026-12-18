# Stude

An offline-first CBSE study companion for Android (classes 8 to 12), with a
study buddy called **Dumpy**. Focus timer with a lock screen, GitHub-style
activity map, a roadmap you can customise, a dashboard of where the marks are,
and official CBSE notices and PDFs inside the app.

No login. No personal data. No chatbot.

## Layout

```
packages/stude_core/   pure Dart logic + tests (start here)
supabase/migrations/   public read-only content schema
docs/ARCHITECTURE.md   decisions, Dumpy moods, screens, design direction
```

## Run the core tests

```
cd packages/stude_core
dart pub get
dart test
```

Needs the Dart SDK 3.5 or newer (it comes with Flutter).

## App (Flutter)

`app/` holds the Android app. It has not been compiled yet. To run it:

```
cd app && flutter create --platforms=android . && flutter pub get && flutter run
```

Then add the Kotlin snippet from `docs/ANDROID_LOCK.md`. Roadmap content is sample data.

## Backend

Supabase project `stude` (ap-south-1). Schema is in `supabase/migrations/0001_content_schema.sql` and is already applied. Tables are read-only to the app through the publishable key (RLS). Notices and documents are empty until the scraper exists; the app shows empty states and caches whatever it last fetched.

## Scraper
Scraping runs inside Supabase, so no secrets live in GitHub. The Edge Function `supabase/functions/scrape` is called by pg_cron (`supabase/migrations/0002_scrape_cron.sql`): notices every 15 minutes, documents (sample papers and marking schemes for classes 10 and 12, syllabus 9-12) hourly. It only upserts, never deletes, and a run that finds nothing (or far less than we hold) is logged in `scrape_runs` and writes nothing. CBSE publishes sample papers only for classes 10 and 12.
`scraper_local/` holds the Python equivalents for running by hand: `cd scraper_local && pip install -r requirements.txt pytest && pytest && python scrape.py --dry-run`

## Curriculum data

`data/content/*.json` holds the official syllabus structure for classes 8-12 (CBSE 2026-27 curriculum PDFs; NCERT for class 8), extracted with gaps listed in each file. `python data/build_seed.py` turns it into `supabase/seed/`, and it was loaded into Supabase directly (already applied). Per-chapter marks are the unit's syllabus marks split evenly across its chapters: an estimate until real paper-trend reports are loaded.
