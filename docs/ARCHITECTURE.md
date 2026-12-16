# Stude: architecture and design notes

Stude is an offline-first Android study companion for CBSE classes 8 to 12.
A small character, **Dumpy**, studies with you. JEE, NEET and SAT come later as
extra content, not new code.

## Principles

- **No login, no personal data.** Users are under 18. The only inputs are class,
  stream, which chapters feel weak or good, and optional custom topics. All of it
  lives in a local database on the phone.
- **No big AI.** Planning, trends and Dumpy's moods are plain, testable rules.
- **Official sources only.** Notices and PDFs come from the CBSE portal, with the
  source link and the last-checked date shown on every item.
- **Offline first.** Notices and documents are cached on the phone.

## Stack

| Part | Choice |
|---|---|
| App | Flutter, Android first |
| Local data | SQLite (student state), sessions, roadmap, settings |
| Backend | Supabase: Postgres + Storage + scheduled job for the scraper. Public read-only. |
| Notifications | Local notifications from a background check (WorkManager), no push tokens |
| Core logic | `packages/stude_core`, pure Dart, no Flutter, fully unit-tested |

## stude_core modules

| Module | Job |
|---|---|
| `focus_engine` | Study timer as a state machine built on timestamps. Survives backgrounding and process death. Pause and away time are not credited. |
| `study_log` | Heat map levels, weekly bars, streaks, days since last study. |
| `dumpy` | Picks Dumpy's mood and a message key from the situation. |
| `roadmap` | Subject, chapter, topic tree. Students add, rename, remove and reorder topics. Marks-weighted progress. |
| `planner` | On-demand day-by-day plan with exact topics and minutes, and a revision phase before each exam. |
| `paper_trends` | Average marks, trend and projection per chapter from tagged past-paper questions. |
| `dashboard` | Effort-vs-marks points and quadrants for the chart. |
| `notice_classifier` | Reads a circular title and says which classes it is for. |

### Focus rules

- Phases: focus 25 min, short break 10, long break 30 after 4 blocks (all editable).
- The clock is `now - phaseStart - frozenTime`. Nothing counts ticks, so it cannot drift.
- Leaving the app for more than 20 s freezes the clock for the extra time and counts
  one distraction. Shorter glances are free.
- Stopping a block early logs the credited minutes as "not completed".
- `isLocked` is true during a focus block. The UI uses it for the lock screen.

### Lock screen on Android

"Once started it should not close" is done in layers, and honestly it cannot be
made unbreakable without device-owner (kiosk) rights, which a normal app does not get:

1. Foreground service plus wake lock keep the timer alive and the screen on.
2. Back button and swipe-back are blocked while `isLocked`.
3. Screen pinning (`startLockTask`) holds the student in the app. Android always
   lets the user leave with the pin-exit gesture. That is a safety feature and is fine.
4. The engine does the rest: leaving costs credited time and makes Dumpy sad,
   so the lock is motivation, not a trap.

## Dumpy

A soft blob with a simple face, drawn in code (CustomPainter) so every mood is a
few parameters, not an image set. Moods follow the emotion sheet you shared:

| Mood | When | Look |
|---|---|---|
| normal | idle, nothing special | pale teal blob, flat mouth |
| excited | first launch, good morning | yellow, `>_<` eyes |
| focused | during a focus block | sage green, closed calm eyes |
| happy | on a break, some study today | pink, `>u<` |
| proud | session done, daily goal met | peach, smug smile |
| surprised | new personal record | peach, round mouth |
| tired | session paused | grey, droopy eyes |
| sleepy | late night | light blue, half-closed eyes |
| worried | left the app once, 2 days away | lavender, wide eyes |
| grumpy | left the app twice or more | red tulip shape, frown |
| sad | 3+ days away | blue, tear marks |
| stressed | exam within 14 days and behind plan | salmon, swirl eyes |

Message keys (for example `deep_focus`, `miss_you`) are looked up in English and
Hindi string files. No text lives in the core.

## Screens

1. **Home**: greeting, week strip, Dumpy card with a start button, today's tasks,
   latest notices (from the first reference: warm cards, rounded, big greeting).
2. **Focus (locked)**: Dumpy, a large `25:00`, session dots, time studied today,
   the roadmap strip with the current topic (from the tomato timer reference).
3. **Progress**: GitHub-style activity map (orange scale), weekly bar chart, streaks.
4. **Roadmap**: a winding path of chapters with progress rings; tap a chapter for
   its topics, add or reorder your own (from the course-progress path reference).
5. **Dashboard**: subject rings, marks-weight bars, effort-vs-marks bubbles.
6. **Library and notices**: official PDFs, opened in-app, downloadable.
7. **Plan my time**: asks for hours per day, shows the plan only on request.

### Visual direction from your references

- Warm cream background, butter yellow primary (`#F5B82E`), cocoa brown and olive
  green accents, orange heat scale for the activity map.
- Very rounded cards and a floating pill navigation bar with a round yellow action button.
- Heavy, large timer digits; small quiet labels.
- Tall pill-shaped bars for the weekly chart (from the emotions card).
- Dumpy is the only illustration. No stock art.
- Dark mode later, using the near-black and lime style as a second theme.

## Content pipeline (offline, run by you)

1. Collect past papers and marking schemes, tag each question with chapter, marks and type.
2. `PaperTrends.analyze` computes the numbers, which are written to `paper_stats`
   and the chapters' `avg_marks`.
3. The notice scraper reads the CBSE portal, validates each run (zero results counts
   as failure), keeps old data on failure, tags classes with `NoticeClassifier`,
   and stores the PDF in the `official-docs` bucket.

## Not built yet

- Flutter app shell and screens, Dumpy painter, local database.
- Notice scraper and its scheduled job.
- Real chapter and subtopic content, and paper tagging.
- Hindi strings.
