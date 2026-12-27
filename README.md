# TickTick v2 (Time-Boss)

A cross-platform (Android + Windows) task manager and planner, built from scratch in Flutter with a Supabase backend for real-time sync.

- **Blueprint:** `.claude/FINAL_BLUEPRINT.md`
- **Database schema:** `supabase/schema.sql`
- **Flutter app:** `app/`
- **Backend:** Supabase (Postgres + Realtime + Auth) — URL and publishable key in `app/lib/data/config.dart`

## Feature scope

| Area | Features |
|---|---|
| Sync | Offline-first local cache (SQLite/Drift), real-time cross-device sync via Supabase Realtime, last-write-wins merge |
| Auth | Email/password now; Google sign-in (deferred — button shown disabled until enabled in Supabase) |
| Planner | Calendar view with drag-and-drop rescheduling, timeline/time-blocking, goals (deadline / check-in / accumulation) with milestones, Pomodoro focus timer with distraction-blocking mode, stats dashboard |
| Tasks | Lists with custom colors, subtasks, priorities, due dates & reminders, recurring tasks (daily/weekly/custom), tags, NLP quick-add (`"tomorrow 5pm meet team"` parses itself) |
| Import/Export | TickTick JSON, Todoist CSV, Microsoft To Do CSV, plain text/Markdown; export mirrors TickTick JSON |
| Theming | Dark / light / auto on both platforms |

## Repository layout

```
ticktick v2/
├── app/                  # Flutter project (project name: ticktick, org: dev.ticktick)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── core/         # NLP parser, repeat engine, LWW merge, colors
│   │   ├── data/
│   │   │   ├── config.dart    # Supabase URL + publishable key
│   │   │   └── db/            # Drift tables + app database (local cache)
│   │   ├── state/        # Riverpod providers
│   │   └── ui/           # screens & widgets
│   ├── android/          # Android target (package dev.ticktick.ticktick)
│   ├── windows/          # Windows target
│   └── pubspec.yaml
├── supabase/
│   └── schema.sql        # tables, RLS policies, trigger, realtime publication
└── .claude/FINAL_BLUEPRINT.md
```

## Prerequisites

- **Flutter** (3.50+; the app targets Flutter's Android + Windows desktop) with:
  - Android toolchain (SDK + `cmdline-tools`, licenses accepted)
  - Windows desktop toolchain (Visual Studio with C++ workload)
- **Supabase account** — one project with the schema applied
- **VS Code** (recommended) with the **Flutter** and **Dart** extensions

## Setup

### 1. Backend (once)

1. Create a Supabase project.
2. Open the SQL Editor and run `supabase/schema.sql` — it creates `profiles`, `lists`, `tasks`, `goals`, `pomodoro_sessions`, RLS policies (each user can only see their own rows), an auto-create-profile trigger, and adds the tables to the `supabase_realtime` publication.
3. Copy the **publishable key** (Settings → API) into `app/lib/data/config.dart`.
   - The publishable key is safe to commit; RLS enforces per-user access.
   - **Never commit the secret key.**

### 2. App

```bash
cd app
flutter pub get
```

### 3. Run

**Windows desktop:**

```bash
flutter run -d windows
```

**Android:**

```bash
flutter run -d <your-device>
```

**VS Code:** open the `app/` folder, run `flutter pub get` from the integrated terminal, then press **F5** (a launch config is provided in `.vscode/`). Pick the Windows or Android target in the debug toolbar.

### 4. Sync

On launch, sign in with email/password. Your local database acts as the offline cache: writes go local first, then flush to Supabase; incoming remote changes are merged with last-write-wins per field.

## Security notes

- Only the Supabase **publishable** key lives in this repo (safe — RLS protects data per user).
- `.gitignore` blocks `.env*`, `*.key`, and local tooling state from being committed.
- Google OAuth (deferred): later, create a Desktop OAuth client in Google Cloud Console, paste its credentials into Supabase Auth → Providers → Google. For Android device sign-in you'll also need an Android OAuth client with the app's SHA-1 fingerprint (`keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore`, package `dev.ticktick.ticktick`). No app-code changes required.

## Build status

The build runs in phases per the blueprint:

1. ✅ Backend: Supabase schema live and verified (RLS + realtime active)
2. 🔧 Spine: Drift data layer, NLP parser, repeat engine, merge/outbox (in progress in the build session)
3. ⏳ Feature agents: lists UI · calendar DnD · timeline + goals · Pomodoro + stats · import/export
4. ⏳ Auth + sync + theming, then build/fix and verification pass

## Contributing / development

- State management: Riverpod (`StateNotifier`)
- Local DB: Drift (type-safe SQLite) — `sqflite` on Android, `sqflite_common_ffi` on Windows
- Run `flutter analyze` and `flutter test` before committing
- Commit style: short imperative subject; one logical step per commit
