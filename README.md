# Time Boss

A cross-platform (**Android + Windows**) task manager and planner, built from scratch in Flutter with a **Supabase** backend for real-time sync.

<p align="center">
  <img src="assets/hero.png" alt="Time-Boss planner UI" width="820">
</p>

<table>
  <tr>
    <th align="center">📅 Planner</th>
    <th align="center">⚡ NLP Quick-Add</th>
    <th align="center">🎯 Goals & Pomodoro</th>
    <th align="center">🔄 Sync</th>
  </tr>
  <tr>
    <td align="center">Calendar drag-and-drop, timeline / time-blocking</td>
    <td align="center">Type <code>tomorrow 5pm meet team</code> — it parses itself</td>
    <td align="center">3 goal types, milestones, focus timer with distraction block</td>
    <td align="center">Offline-first cache + Supabase Realtime</td>
  </tr>
</table>

<p align="center">
  <img src="assets/sync_badge.svg" alt="Live sync via Supabase Realtime" width="270">
</p>

## 📖 About

**Time Boss** is an offline-first, cross-platform productivity powerhouse inspired by TickTick. It combines task management, calendar scheduling, time blocking, goal tracking, and Pomodoro focus sessions into a single cohesive app for Windows and Android. 

Designed for speed and reliability, Time Boss uses **Drift (SQLite)** for lightning-fast local persistence and **Supabase Realtime** for instant cross-device synchronization. Whether you're capturing thoughts on the go with natural language quick-add, planning your week with drag-and-drop calendar rescheduling, or building long-term habits with milestone goals and productivity stats, Time Boss keeps everything in sync without missing a beat.

## ✨ How quick-add feels

Type a natural sentence — the NLP engine extracts the date, time, list, tags, and priority, then files the task for you:

<p align="center">
  <img src="assets/quickadd_demo.gif" alt="Animated NLP quick-add demo" width="560">
</p>

## 🧩 Feature scope

| Area | Features |
|---|---|
| **Sync** | Offline-first local cache (SQLite/Drift), real-time cross-device sync via Supabase Realtime, last-write-wins merge |
| **Auth** | Email/password now; Google sign-in (deferred — button shown disabled until enabled in Supabase) |
| **Planner** | Calendar view with drag-and-drop rescheduling, timeline/time-blocking, goals (deadline / check-in / accumulation) with milestones, Pomodoro focus timer with distraction-blocking mode, stats dashboard |
| **Tasks** | Lists with custom colors, subtasks, priorities, due dates & reminders, recurring tasks (daily/weekly/custom), tags, NLP quick-add |
| **Import/Export** | TickTick JSON, Todoist CSV, Microsoft To Do CSV, plain text/Markdown; export mirrors TickTick JSON |
| **Theming** | Dark / light / auto on both platforms |

## 🗂 Repository layout

```
ticktick v2/
├── app/                  # Flutter project (name: ticktick, org: dev.ticktick)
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
├── assets/               # README images & animations
├── supabase/
│   └── schema.sql        # tables, RLS policies, trigger, realtime publication
└── .claude/FINAL_BLUEPRINT.md
```

**Project links**

- 📐 Blueprint — `.claude/FINAL_BLUEPRINT.md`
- 🗄️ Database schema — `supabase/schema.sql`
- ☁️ Supabase config (URL + publishable key) — `app/lib/data/config.dart`

## 📦 Prerequisites

- **Flutter** (3.50+) with:
  - Android toolchain (SDK + `cmdline-tools`, licenses accepted)
  - Windows desktop toolchain (Visual Studio with C++ workload)
- **Supabase account** — one project with the schema applied
- **VS Code** (recommended) with the **Flutter** and **Dart** extensions

## 🚀 Setup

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

| Target | Command |
|---|---|
| Windows desktop | `flutter run -d windows` |
| Android | `flutter run -d <your-device>` |

**VS Code:** open the `app/` folder, run `flutter pub get` from the integrated terminal, then press **F5**. Pick the Windows or Android target in the debug toolbar.

### 4. Sync

On launch, sign in with email/password. Your local database acts as the offline cache: writes go local first, then flush to Supabase; incoming remote changes are merged with last-write-wins per field.

## 🔒 Security notes

- Only the Supabase **publishable** key lives in this repo (safe — RLS protects data per user).
- `.gitignore` blocks `.env*`, `*.key`, and local tooling state from being committed.
- **Google OAuth (deferred):** later, create a Desktop OAuth client in Google Cloud Console, paste its credentials into Supabase Auth → Providers → Google. For Android device sign-in you'll also need an Android OAuth client with the app's SHA-1 fingerprint:
  ```powershell
  keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore
  ```
  (package `dev.ticktick.ticktick`). No app-code changes required.

## 🏗 Build status

The build runs in phases per the blueprint:

1. ✅ **Backend** — Supabase schema live and verified (RLS + realtime active)
2. 🔧 **Spine** — Drift data layer, NLP parser, repeat engine, merge/outbox *(in progress in the build session)*
3. ⏳ **Feature agents** — lists UI · calendar DnD · timeline + goals · Pomodoro + stats · import/export
4. ⏳ **Auth + sync + theming**, then build/fix and verification pass

## 🛠 Development

- State management: Riverpod (`StateNotifier`)
- Local DB: Drift (type-safe SQLite) — `sqflite` on Android, `sqflite_common_ffi` on Windows
- Run `flutter analyze` and `flutter test` before committing
- Commit style: short imperative subject; one logical step per commit
- README art is generated: `python tools/gen_assets.py` regenerates `assets/*`
