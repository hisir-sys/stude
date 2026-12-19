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

## My syllabus and paper check
- **My syllabus**: photo (on-device text recognition, Google ML Kit) or typed text is matched to official chapters by `SyllabusMatcher` (stude_core), then the student ticks or unticks chapters and saves it as an exam scope (for example "Half-yearly"). The plan screen can plan for one scope only.
- **Check my paper**: photo or typed question paper is split into questions and each is linked to a chapter. The student enters the marks they got (a phone cannot judge handwritten answers), and `PaperAnalyzer` ranks the chapters that cost the most marks and can mark them weak in the roadmap.
- Photos are read on the phone and deleted afterwards; nothing is uploaded. Android needs `minSdkVersion 21` or higher for ML Kit (the Flutter default).
- Text recognition is Latin script only, so Hindi-script papers need the text typed.

## Chapter PDFs
Job `chapters` in the scrape function probes NCERT `<code>NN.pdf` files and links them to chapters only when the file count equals our chapter count. NCERT's server currently sends an incomplete certificate chain, so the check fails TLS and links nothing; it will start working when NCERT fixes it. Syllabus PDFs (classes 9-12) are already in the Syllabus folder.

## Marks
Chapter marks marked `published` come from public weightage analyses (class 12 Physics, Chemistry, Biology, Economics, Accountancy; six class 10 Maths chapters). Everything else is still the even split of unit marks. Sources are in `data/content/paper_trends.json`.

## Build
`cd app && bash tool/setup_android.sh && flutter pub get && flutter run`. GitHub Actions (`ci.yml`) runs the same steps, the core tests and a release APK build on every push; the APK is attached to the run as an artifact.
