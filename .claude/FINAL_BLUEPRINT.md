# TickTick v2 — Final Build Blueprint

> Supersedes `BLUEPRINT.md` and `BLUEPRINT_v1_nosync.md`. This is the single build plan.
> Cross-platform planner (Windows + Android) with real-time Supabase sync, Google sign-in, and importers for TickTick/Todoist/To Do.

---

## 1. What the original TickTick does (recon summary)

From the `TickTick/replica/` analysis pack + public docs (no decompilation needed):

- **Tasks + Calendar are one entity**: a task with a due date renders as a calendar event; dragging a chip to another day reschedules it.
- **Lists as folders**: custom names/colors/backgrounds; Inbox default; kanban status inside a list.
- **Task fields**: title, notes, due/start, reminders, priority 0–3, subtasks, tags, repeat rules, attachments.
- **Repeat engine**: daily/weekly/monthly/custom "every N days"; completing generates the next occurrence.
- **Habits**: daily/weekly counters, streaks, own stats screen.
- **Pomodoro**: 25/5 cycles attachable to tasks; focus time logged.
- **Quick-add NLP**: `tomorrow 5pm meet team @work #tag` parsed client-side.
- **Sync**: original is cloud-first (their backend). We rebuild this as **Supabase** with offline-first local cache.
- **Themes**: light/dark/auto + accent themes.

## 2. Feature scope (final)

### 2.1 Cross-platform & sync
| Feature | Detail |
|---|---|
| Platforms | One Flutter codebase → **Windows desktop + Android** (debug APK; release signing later) |
| Real-time sync | **Supabase**: Postgres + Realtime (postgres_changes) + Auth. Write path: UI → repo → local SQLite + outbox → debounced push → other devices merge via realtime. Conflict rule: **last-write-wins per field** (row carries `updated_at`; field-level jsonb `state` for subtasks/tags). |
| Offline | App is fully usable offline; outbox drains when connectivity returns; sync-status indicator in the shell |
| Theming | Light / dark / **auto** (follows OS), persisted locally + synced in `profiles` row |

### 2.2 Auth (new)
| Feature | Detail |
|---|---|
| **Google sign-in (primary)** | Supabase Auth OAuth (Google) — no Google Cloud project needed: Supabase hosts the OAuth flow; on first login a `profiles` row auto-creates via DB trigger. |
| Email/password (secondary) | Same Supabase Auth; useful for testing/air-gapped. |
| Device identity | `device_id` stored in SharedPreferences; sync engine tracks `synced_at` watermark per device. |
| Session | Supabase JWT kept in flutter secure storage; token refresh handled by the SDK. |

### 2.3 Import (new)
| Feature | Detail |
|---|---|
| **Import from TickTick** | Users download their data from ticktick.com → Account → "Export data" (JSON: lists, tasks, notes, completions) and/or CSV. Importer maps TickTick JSON fields (`lists[]`, `tasks[]` with `content`, `dueDate`, `startTime`, `reminders[]`, `priority`, `recurringRule`, `tags[]`, `checkItems[]`) → our schema. |
| **Import from Todoist** | CSV (project, section, name, content, due_string, priority, labels) via Supabase's published todoist export format / their "Export data" CSV. |
| **Import from Microsoft To Do** | CSV from To Do web → Settings → Export. |
| **Plain text/Markdown** | One line = one task; `NLP parser` re-used, so `tomorrow 5pm` works in imported text files too. |
| UX | Settings → "Import & Export": pick source, pick file (Windows: file dialog; Android: document picker), **dry-run preview** (counts + samples), then import. Import creates a special list `Imported` or maps to existing lists by name (merge option). Export: our data → JSON + CSV (mirrors TickTick's export shape so round-trip works). |

### 2.4 Planner features
| Feature | Detail |
|---|---|
| Calendar | Month grid (`table_calendar`), week/day agenda; **drag-and-drop reschedule** (chip → day cell → `repo.moveTask`); today highlight; task dots/chips colored by list |
| Timeline / time-blocking | Horizontal day lanes, 30-min grid; tasks as blocks at `start..due` (duration defaults 1h); drag to move, right-edge drag to resize; week/month zoom |
| Lists | Create/rename/reorder/archive; **custom colors** (12-palette + custom picker); project-like grouping via color; kanban status (Todo/Doing/Done) inside a list |
| **Goals (3 types)** | **Deadline** — "finish X by date" (milestones with due dates); **Check-in** — "3×/week" (recurring hits, rolling window); **Accumulation** — "100 km" (monotone total, optional linked habit/task). Each: progress bar, milestones list, completion celebration state. Goals can live in their own list for task-linking |
| **Pomodoro + focus blocking** | Configurable focus/break/long-break (persisted), cycles; sessions log to `pomodoro_sessions` (per-task or standalone); **Block mode**: Android → fullscreen kiosk activity with `WAKE_LOCK`, hides status bar (immersive sticky); Windows → borderless maximized window. Shows only timer + task title + stop |
| **Stats dashboard** | **Productivity score** (planned vs completed, 7/30-day), **focus time** (pomodoro totals, per day/week bar), **check-in rate** (habits+goals), **completion heatmap** (GitHub-style). All computed locally from DB |

### 2.5 Core task management
| Feature | Detail |
|---|---|
| Tasks | CRUD, subtasks (checklist), priorities 0–3 (flag colors), due/start dates, reminders (local notifications, multiple per task) |
| Recurring | daily, weekdays, weekly, monthly, yearly, "every N days"; on-complete → generate next (repeat_engine, unit-tested) |
| Views | **List**, **Calendar**, **Timeline** + global "All tasks"/"Today"/"Upcoming" smart lists |
| Tags | free-form, colored chips, filter |
| Quick add | FAB → sheet: **live NLP preview** as you type: dates (`tomorrow`, `15 jan`, `next friday`), times (`5pm`), repeats (`every mon`), `@list`, `#tag`, `!1..!3` priority |
| Search | full-text on title+notes, filter chips (list/tag/priority/status) |

### 2.6 Explicitly out of scope
Voice capture, AI, collaboration/sharing, email reminders, home-screen widgets, attachments UI (column kept in schema), release-store publishing.

## 3. Tech stack

| Layer | Choice | Why |
|---|---|---|
| UI | **Flutter** (3.50.4, Dart 3.14.4 — installed) | One codebase: Windows + Android |
| State | **Riverpod** | Testable, async-first |
| Local DB | **Drift** (sqflite Android / sqflite_ffi Windows) | Offline-first cache; same queries both platforms |
| Cloud | **Supabase** (`supabase` Dart SDK): Postgres, Auth, Realtime, Storage(n/a) | Real-time sync + Google OAuth + email/password, SQL 1:1 with local schema, free tier |
| Auth UX | Google button + email/password on one screen | Supabase handles both; RLS `auth.uid()` |
| Import | `file_picker` / Windows file dialog + JSON/CSV parsers (no external import API) | Works offline; TickTick export is a file you download anyway |
| Reminders | `flutter_local_notifications` | Per-platform |
| DnD | Custom `DragTarget` + `table_calendar` for month grid | Control over reschedule UX |
| NLP | Hand-rolled Dart parser (~300 LOC) | TickTick-style, no API |
| Tests | `flutter_test`, Drift in-memory, widget tests | |

### Supabase schema (`supabase/schema.sql` in repo — one-click setup)

```sql
profiles(id pk = auth.uid, name, theme_mode text default 'auto', device_id text, created_at, updated_at)
lists(id pk, user_id, name, color, status, position, is_archived, updated_at)
tasks(id, user_id, list_id, title, notes, due timestamptz, start timestamptz, remind jsonb,
      priority int, subtasks jsonb, tags jsonb, repeat_rule text, completed bool,
      completed_at timestamptz, position int, updated_at)
goals(id, user_id, title, type check in ('deadline','checkin','accumulation'),
      target numeric, progress numeric, unit text, due date, milestones jsonb, updated_at)
pomodoro_sessions(id, user_id, task_id null, started_at, duration int, completed bool, created_at)
```

- RLS: `auth.uid() = user_id` on every table.
- Trigger: `create profiles row on auth.users insert`.
- Realtime: `postgres_changes` on lists/tasks/goals/pomodoro_sessions; client merges per-field LWW.

## 4. App architecture

```
lib/
  main.dart                  # DI, theme wiring, auth gate, realtime bootstrap
  core/
    nlp_parser.dart          # quick-add + import-text parsing (unit-tested)
    repeat_engine.dart       # next-occurrence computation
    merge.dart               # LWW field merge
    colors.dart
  data/
    db/                      # Drift tables + app_db (generated)
    repo/                    # tasks, lists, goals, pomodoro, profiles
    sync/                    # supabase_client, outbox, realtime_listener, watermarks
    auth/                    # google/email login, session management
    import/                  # ticktick_importer, todoist_importer, todo_importer, txt_importer, exporter
  state/                     # Riverpod providers: task_provider, sync_provider, auth_provider, pomodoro_controller
  ui/
    shell/                   # nav rail (Windows) / bottom bar (Android): lists | calendar | timeline | goals | focus | stats | settings
    auth/                    # login screen (Google button + email/password)
    lists/                   # list view, task row, detail, subtasks
    quick_add/               # FAB sheet with live NLP preview
    calendar/                # month grid, week/day, drag reschedule
    timeline/                # time-block lanes
    goals/                   # goal cards, milestones
    focus/                   # pomodoro + block-mode kiosk
    stats/                   # score, focus time, heatmap
    settings/                # account, theme, sync status, **import/export**
```

Key flows:
- **Write**: UI → repo → local DB + outbox → 1s-debounced Supabase push → realtime merges others.
- **Reschedule**: calendar chip → `DragTarget` → `repo.moveTask(id, date)`.
- **Login**: Google OAuth via Supabase → profiles trigger → `device_id` registered → historical pull (initial full sync by `updated_at` cursor) → realtime stream starts.
- **Import**: Settings → pick source+file → parse → preview (N rows, M lists, date range) → merge strategy (new list / map to existing by name) → insert via same repo write path (so it syncs).

## 5. Requirements to build

**On this machine (verified ✅)**: Flutter 3.50.4, Dart 3.14.4, Android SDK (build-tools/platforms/emulator), Visual Studio C++ workload (Windows runner), Java 25, Git.

**You do (one-time, ~5 min)**:
1. Create free **Supabase** project (supabase.com → New project).
2. In SQL editor: run `supabase/schema.sql` from the repo.
3. Auth → Providers: enable **Google** (Supabase hosts the OAuth; optionally add your domains, not required for dev), plus **Email** for testing.
4. Give me the **Project URL + anon key** → they go into `lib/data/config.dart` (gitignored) / `.env`; app runs offline fine without them.

**Packages added**: `supabase_flutter`, `flutter_riverpod`, `drift` (+build_runner), `table_calendar`, `flutter_local_notifications`, `file_picker`, `csv`, `intl`, `path_provider`.

**VS Code** (your chosen editor): Flutter+Dart extensions; `flutter run -d windows` or F5; Android via USB/emulator.

## 6. Build plan (≤8 sub-agents, as you allowed)

| # | Agent | Scope |
|---|---|---|
| 0 | *(me — spine)* | `flutter create` (windows,android), Drift schema+migrations, repos, NLP parser, repeat engine, outbox skeleton, config placeholder, CI-less test harness. **Unit tests for NLP + repeat + merge.** |
| 1 | **Lists UI** | list view, task row/detail, subtasks, priorities, tags, quick-add sheet w/ live NLP preview |
| 2 | **Calendar** | month grid, week/day agenda, drag-reschedule, today highlight |
| 3 | **Timeline + Goals** | time-block lanes w/ drag+resize; goal cards (3 types) + milestones + progress |
| 4 | **Pomodoro + Stats** | timer, block-mode kiosk (Win+Android), session log, dashboard (score, focus time, heatmap) |
| 5 | **Auth + Sync + Theme** | Supabase client, Google + email login, outbox drain, realtime LWW merge, sync status, light/dark/auto |
| 6 | **Import/Export** | TickTick JSON, Todoist CSV, To Do CSV, plain-text; dry-run preview; JSON/CSV export |
| 7 | **Build/fix** | `flutter analyze` clean, run on Windows, wire shell nav, smoke all screens |
| 8 | **Verify/report** | feature checklist, widget tests, README setup docs, final report |

Order: 0 → (1,2,3,4,6 in parallel) → 5 → 7 → 8. *(6 parallel is allowed: ≤8 total agents including me doing 0.)*

## 7. Definition of done

- [ ] Windows app runs; Android debug APK builds.
- [ ] **Google login works** (dev: Supabase test account fallback with email).
- [ ] Two app instances sync real-time via Supabase; offline edits merge (LWW).
- [ ] **Import**: a TickTick-export JSON and a Todoist CSV both load with lists/tasks preserved; export round-trips.
- [ ] Quick add parses `tomorrow 5pm meet team @work !2` and `every mon water #health`.
- [ ] Calendar DnD reschedule reflects in timeline + list + cloud.
- [ ] Goals: all 3 types with milestones; progress persists & syncs.
- [ ] Pomodoro block mode on Windows (borderless) + Android (kiosk); focus time in stats.
- [ ] Stats dashboard: productivity score, focus time, check-in rate, heatmap.
- [ ] `flutter test` green; `flutter analyze` clean.
- [ ] README: Supabase project + schema + Google provider setup + run commands (incl. VS Code).
