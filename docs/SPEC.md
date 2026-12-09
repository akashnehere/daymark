# DAYMARK — Native iOS Product & Technical Specification

> **Build your everyday. Local first.**  
> A 100% native iOS (SwiftUI + WidgetKit + App Intents) personal habit tracker with OLED-dark polish and first-class Lock Screen, Home Screen, and Control Center widgets.

---

## 1. Why Native iOS Only

DAYMARK is built **exclusively for iOS (iOS 17.0+, with iOS 18+ Control Center / Lock Screen quick controls)** in Swift and SwiftUI rather than a hybrid web wrapper:
- **Zero bridge or split-brain state:** One shared Swift domain & storage layer (`DaymarkCore`) serves the main app, WidgetKit Home/Lock Screen widgets, interactive `AppIntent` buttons, and `ControlWidget` actions directly from the App Group container.
- **Instant tactile responsiveness:** Native `SF Pro Rounded` typography, `UIScreen` safe areas, native haptics, Face ID lock, and continuous-corner SwiftUI surfaces.
- **Deep OS integration:** Interactive Home Screen widgets (even when the app is terminated), Lock Screen gauges, Control Center / Action Button triggers (`ControlWidget`), and deterministic `UNUserNotificationCenter` reminders.

For visual conventions and Swift patterns adapted from `dimeApp`, see [CODING_GUIDELINES.md](./CODING_GUIDELINES.md).

---

## 2. Product Principles

- **Widgets are first-class:** Glanceable daily progress and one-tap Home Screen check-ins are the core daily loop.
- **Zero-friction check-ins:** Tapping a checkbox habit toggles completion immediately—no confirmation dialogs. Numeric and duration habits open a compact bottom sheet stepper.
- **Local-first ownership:** All data stays on-device in the App Group container. No login, no cloud requirement, no subscriptions, no ads, and no artificial XP/gamification.
- **Schedule-aware fairness:** Streaks and consistency are computed strictly over *scheduled* opportunities. Unscheduled days never break a streak or lower consistency.

---

## 3. Visual Identity & UI Elements

### Palette & Typography
- **OLED Dark Primary (`PrimaryBackground` `#000000` / `#08090B`):** True OLED canvas with `#24272D` (`SecondaryBackground`) and `#16181D` (`TertiaryBackground`) continuous-corner cards (`style: .continuous`) and `Outline` (`#2E313A`) hairline strokes.
- **Accent (`AccentLime` `#C4F36B`):** Completion rings, active checkmarks, positive consistency indicators, and heatmaps.
- **Typography:** `SF Pro Rounded` default (`Font.app(_:weight:)` stored in App Group `UserDefaults` so app and widgets stay visually unified), with `.monospacedDigit()` on all percentages, streaks, and targets.

### Signature UI Components (Inspired by `dimeApp`)
1. **Floating Custom Tab Bar + Central `+` Capsule (`CustomTabBar`):**
   - 4 primary destinations (**Today**, **Insights**, **History**, **Settings**) flanking a central floating capsule `+` button (`65×38`, `glassBackground(in: Capsule())`).
   - Tap `+`: opens New Habit sheet (or Quick Check-In picker).
   - Long-press `+`: opens glass popover menu (`New Habit`, `Quick Log`).
2. **Floating Top Toast Banner (`ToastWindow` / `Toasts.shared`):**
   - Non-blocking glass pill in the top safe-area band for confirmations (`"Habit completed"`, `"Backup exported"`) and validation problems (`"Enter a habit name"`).
3. **Daily Progress Ring Card (`RingView`):**
   - Circular trim ring with rounded line caps (`AccentLime` over `TertiaryBackground`), large tabular percentage, `X/Y completed` subtitle, and contextual status line.
4. **Habit Row Cards:**
   - `30×30` tinted squircle icon badge (`color.opacity(0.23)`), habit title, metadata (`Category · Target · Current Streak`), and right-aligned tactile completion control (check ring for checkbox habits, compact progress pill/bar for numeric & duration habits).
5. **Inset Summary Blocks (`InsightsSummaryBlockView` style):**
   - `RoundedRectangle(cornerRadius: 12, style: .continuous)` tiles on `TertiaryBackground` with optional selection `Outline` stroke for 7D/30D consistency, active streaks, and total completions.

---

## 4. Screens & User Flows

1. **Today (`TodayView`)** — Default landing tab
   - Header: Local date kicker (`WEDNESDAY, 9 DECEMBER`) + `Today.` title + optional filter/manage habits shortcut.
   - Daily Progress Card: `RingView`, completion %, `X/Y completed`, status copy (or `"Rest day · No habits scheduled"` when none are due).
   - Scheduled Habits List:
     - **Checkbox habit:** Single tap toggles `completed` ↔ `pending` with subtle haptic feedback and immediate widget timeline reload.
     - **Numeric / Duration habit:** Single tap opens a compact `NumericStepperSheet` (`+1`, `+5`, `+15`, custom number pad, `Mark Complete`, `Reset`).
   - Swipe or long-press context menu on a habit row: `Edit Habit`, `Skip Today`, `Pause`, `View History`.
2. **Insights (`InsightsView`)** — Analytics & consistency
   - Period switcher (`7D`, `30D`, `90D`, `All`) keyed via `DashboardKey` for debounce-safe async calculation.
   - Summary blocks: Overall Scheduled Consistency %, Best Active Streak, Total Completions.
   - Calendar Completion Heatmap (GitHub-style grid colored in `AccentLime` opacity steps).
   - Daily Completion Trend chart (native Swift `Charts` framework) + Per-Habit breakdown list (current streak, longest streak, scheduled consistency %).
3. **History (`HistoryView`)** — Retroactive log browser & habit catalog access
   - Interactive monthly/weekly calendar strip to inspect any date from the earliest `startDate` through `today`.
   - Lists habits scheduled on the selected date; allows toggling or editing values retroactively, immediately recomputing streaks and reloading widgets.
   - Top-bar button to open **Manage Habits** (`HabitsCatalogView`: create, edit, reorder, pause, archive, delete).
4. **Settings (`SettingsView`)** — Local-first configuration
   - Grouped sections (`SettingsSectionHeader` + `SettingsRowView` with squircle icon badges):
     - **General:** Manage Habits, Week Starts On (`Sunday`/`Monday`), Haptics (`None`/`Subtle`/`Crisp`), Face ID / App Lock (`LocalAuthentication`).
     - **Appearance:** Theme (`Dark` OLED default / `System` / `Light`), Font (`SF Pro Rounded` / `SF Pro`), App Icon selector.
     - **Notifications:** Master permission status + per-habit reminder summary + iOS Settings deep-link if denied.
     - **Widgets:** Widget habit pinning/order, privacy toggle for Lock Screen text.
     - **Data & Backup:** Versioned JSON export (`ShareLink` / `UIDocumentPicker`) and validated JSON restore with preview & confirmation, plus Erase All Data (double-confirmed).

---

## 5. Domain Model & Shared Persistence

All calendar-day keys MUST use local `LocalDateKey` (`"YYYY-MM-DD"`, computed from `Calendar.current.dateComponents([.year, .month, .day], from: date)`) rather than UTC timestamps to guarantee zero midnight drift across timezones and DST changes.

### Persistence Layer (`DaymarkCore`)
- **Storage Engine:** SQLite via **GRDB.swift** (or **SwiftData** / CoreData backed by an App Group store URL). **GRDB + SQLite** in the App Group container (`group.<bundle-id>.daymark/daymark.sqlite`) is recommended for deterministic SQL migrations, atomic upserts, zero `NSManagedObject` thread-confinement friction inside WidgetKit extensions, and fast `Swift` unit testing with `:memory:` databases.
- **Shared Preferences:** `UserDefaults(suiteName: "group.<bundle-id>.daymark")` for `AppFont`, `haptics`, `firstWeekday`, `colourScheme`, `widgetPinnedHabitIds`, and `QuickCheckInFeedback`.

### Schema Tables

#### `habits`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | `TEXT PK` | UUID string |
| `name` | `TEXT NOT NULL` | Max ~60 chars |
| `category` | `TEXT NOT NULL` | e.g., `"Fitness"`, `"Learning"`, `"Health"` |
| `tracking_type` | `TEXT NOT NULL` | `'checkbox' \| 'numeric' \| 'duration'` |
| `target_value` | `REAL NOT NULL` | `1` for checkbox; target quantity/minutes otherwise |
| `unit` | `TEXT NOT NULL` | `''`, `'litres'`, `'min'`, `'pages'`, etc. |
| `color_hex` | `TEXT NOT NULL` | Hex from curated 24-color palette |
| `symbol_name` | `TEXT NOT NULL` | SF Symbol name |
| `start_date` | `TEXT NOT NULL` | Local `YYYY-MM-DD` |
| `status` | `TEXT NOT NULL` | `'active' \| 'paused' \| 'archived'` |
| `sort_order` | `INTEGER NOT NULL` | Display & widget priority |
| `created_at` | `TEXT NOT NULL` | ISO-8601 UTC |
| `updated_at` | `TEXT NOT NULL` | ISO-8601 UTC |

#### `habit_schedules`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | `TEXT PK` | UUID string |
| `habit_id` | `TEXT NOT NULL UNIQUE` | FK → `habits(id) ON DELETE CASCADE` |
| `schedule_type` | `TEXT NOT NULL` | `'daily' \| 'weekdays' \| 'interval' \| 'weekly_quota'` |
| `days_of_week_json` | `TEXT NOT NULL` | JSON `[Int]` ISO weekdays (`1=Mon ... 7=Sun`) |
| `interval_days` | `INTEGER` | Nullable (`N >= 2` days from `start_date`) |
| `weekly_target` | `INTEGER` | Nullable (used by `'weekly_quota'`) |

#### `habit_logs`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | `TEXT PK` | UUID string |
| `habit_id` | `TEXT NOT NULL` | FK → `habits(id) ON DELETE CASCADE` |
| `log_date` | `TEXT NOT NULL` | Local `YYYY-MM-DD` |
| `value` | `REAL NOT NULL` | `0`/`1` for checkbox; accumulated numeric/duration |
| `status` | `TEXT NOT NULL` | `'pending' \| 'partial' \| 'completed' \| 'skipped'` |
| `completed_at` | `TEXT` | ISO-8601 UTC when target first reached |
| `updated_at` | `TEXT NOT NULL` | ISO-8601 UTC |

**Unique Constraint:** `UNIQUE(habit_id, log_date)` — atomic `INSERT ... ON CONFLICT DO UPDATE` from both the app and `AppIntent` widgets.

#### `reminders`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | `TEXT PK` | UUID string |
| `habit_id` | `TEXT NOT NULL` | FK → `habits(id) ON DELETE CASCADE` |
| `mode` | `TEXT NOT NULL` | `'fixed_time' \| 'interval'` |
| `reminder_time` | `TEXT` | `'HH:mm'` local time |
| `interval_hours` | `INTEGER` | Nullable (e.g., every 2 hours) |
| `window_start` | `TEXT` | Nullable `'HH:mm'` |
| `window_end` | `TEXT` | Nullable `'HH:mm'` |
| `enabled` | `INTEGER NOT NULL` | `0` or `1` |
| `notification_ids_json` | `TEXT NOT NULL` | JSON `[String]` of scheduled OS request IDs |

---

## 6. Tracking, Streak & Consistency Rules

Computed by pure Swift engines (`ScheduleEngine`, `StreakEngine`, `AnalyticsEngine`):
1. **`isScheduled(habit, schedule, on: dateKey)`:**
   - `false` if `dateKey < habit.startDate` or `habit.status != .active`.
   - `.daily`: `true`.
   - `.weekdays`: `daysOfWeek.contains(dateKey.isoWeekday)`.
   - `.interval`: `(daysBetween(habit.startDate, dateKey) % intervalDays) == 0`.
2. **Completion:** Completed on `dateKey` iff `log.value >= habit.targetValue` or `log.status == .completed`. (`skipped` logs are neutral—neither completed nor missed, or excluded from denominator per habit setting; default: `skipped` preserves streak without incrementing count).
3. **Current Streak:**
   - Walk backward from `today`:
     - If `today` is scheduled and completed → include `today` and walk backward.
     - If `today` is scheduled and incomplete → do not break yet; start checking from `yesterday` backward so active streaks remain visible throughout the day.
     - Skip unscheduled days without breaking or incrementing.
     - Stop at the first scheduled day `< today` that is incomplete.
4. **Longest Streak:** Max consecutive completed scheduled days from `habit.startDate` through `today`.
5. **Consistency %:** `completedScheduledDays / totalScheduledDaysInWindow` (ignoring pre-`startDate` and unscheduled days).

---

## 7. Widgets, App Intents & Control Center (`DaymarkWidgets`)

### Widget Surfaces
| Family | Kind | Layout & Data | Interaction |
| --- | --- | --- | --- |
| `accessoryCircular` | `LockSummaryWidget` | `Gauge` / `RingView` showing completion % + `X/Y` | Opens `daymark://today` |
| `accessoryRectangular` | `LockSummaryWidget` | `TODAY'S HABITS` + next 3 pending/done items + `+N more` | Opens `daymark://today` *(iOS blocks interactive widget buttons on Lock Screen while locked)* |
| `systemMedium` | `TodayHabitsWidget` | Date header, `%` pill, up to 4 habit rows | Interactive `ToggleHabitIntent` (checkbox) or `IncrementHabitIntent` / deep link `daymark://habit/<id>` |
| `systemLarge` | `WeeklyOverviewWidget` | `THIS WEEK` (`M T W T F S S` rings/dots), active streak, weekly consistency %, and today's habit checklist | Interactive `ToggleHabitIntent` per row |
| `ControlWidget` *(iOS 18+)* | `QuickCheckInControl` | Lock Screen / Control Center / Action Button quick check-in | Launches `OpenTodayIntent` or toggles pinned habit |

### Synchronization & Timeline Rules
- **Direct App Group writes:** `ToggleHabitIntent` and `IncrementHabitIntent` run inside `DaymarkWidgets` (or app process), write directly to `DaymarkCore` SQLite in the App Group container, record brief visual feedback in App Group `UserDefaults` (`QuickCheckInFeedback`), and call `WidgetCenter.shared.reloadAllTimelines()`.
- **Midnight rollover:** Every timeline builds an entry for `.now` plus a scheduled entry at `nextLocalMidnight + 1s` (`00:00:01`) with `.never` / `.after(midnight)` reload policy so widgets reset cleanly at midnight without draining battery.
- **Foreground refresh:** When the main app enters `.active` (`scenePhase == .active`), it refreshes its observable store from `DaymarkCore` so any check-ins performed from Home Screen widgets appear instantaneously.

---

## 8. Target Xcode Workspace Structure

```text
daymark/
├── docs/
│   ├── SPEC.md
│   ├── IMPLEMENTATION_PLAN.md
│   └── CODING_GUIDELINES.md
├── Packages/
│   └── DaymarkCore/                   # Pure Swift package (Models, Date/Schedule/Streak Engines, SQLite Repository, Backup)
│       ├── Package.swift
│       ├── Sources/DaymarkCore/...
│       └── Tests/DaymarkCoreTests/... # Fast `swift test` unit suite
└── ios/                               # Xcode project (Daymark.xcodeproj)
    ├── Daymark/                       # Main iOS SwiftUI App target
    │   ├── App/
    │   │   ├── DaymarkApp.swift
    │   │   └── AppDelegate.swift
    │   ├── Components/
    │   │   ├── CustomTabBar.swift
    │   │   ├── RingView.swift
    │   │   ├── ToastWindow.swift
    │   │   ├── InsightsSummaryBlockView.swift
    │   │   └── NumericStepperSheet.swift
    │   ├── Utilities/
    │   │   ├── Color+Daymark.swift
    │   │   ├── Font+App.swift
    │   │   ├── HapticsManager.swift
    │   │   └── View+Extensions.swift
    │   ├── Views/
    │   │   ├── Today/
    │   │   ├── Insights/
    │   │   ├── History/
    │   │   ├── Habits/
    │   │   └── Settings/
    │   └── Assets.xcassets/
    ├── DaymarkWidgets/                # WidgetKit + AppIntents + ControlWidget extension
    │   ├── DaymarkWidgetsBundle.swift
    │   ├── LockSummaryWidget.swift
    │   ├── TodayHabitsWidget.swift
    │   ├── WeeklyOverviewWidget.swift
    │   ├── QuickCheckInControl.swift
    │   └── HabitIntents.swift
    └── DaymarkUITests/
```

---

## 9. Deliberate Non-Goals (v1)
- No web app, Angular, Capacitor, or Android targets (100% native iOS).
- No authentication/accounts, cloud backend, or third-party analytics/telemetry.
- No subscriptions, ads, or artificial badges/XP gamification.
