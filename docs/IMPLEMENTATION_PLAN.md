# DAYMARK — Native iOS Implementation Plan

This document breaks the [Native iOS Specification](./SPEC.md) and [Coding Guidelines](./CODING_GUIDELINES.md) into concrete engineering phases with deliverables and verification criteria.

---

## Environment Baseline & Setup Notes

Observed on this workstation:
- **Apple Swift `6.4.2`** is active on `PATH` (supports immediate `swift build` and `swift test` for `Packages/DaymarkCore`).
- **`/Applications/Xcode.app` is installed**, while `xcode-select -p` currently points to `/Library/Developer/CommandLineTools`.
- **Action needed before Phase 2/3 Xcode builds:**
  - Point `xcode-select` to Xcode (`sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`) or run `xcodebuild` with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
  - Configure your personal Apple Developer Team & App Group entitlement (`group.<bundle-id>.daymark`) for device installation and WidgetKit sharing.

---

## Phase 0 — `DaymarkCore` Swift Package & Domain Foundations
**Goal:** Build and verify the pure Swift domain layer (`Packages/DaymarkCore`) shared by both the iOS app and the WidgetKit extension.

### Deliverables
1. Initialize Swift Package `Packages/DaymarkCore` (iOS 17+ / macOS test-host compatible so `swift test` runs fast on macOS).
2. Implement `LocalDateKey` (`YYYY-MM-DD` local calendar date value type, weekday calculation, date stepping, DST-safe `daysBetween`).
3. Define `Codable` / `Sendable` domain models: `Habit`, `HabitSchedule`, `HabitLog`, `Reminder`, `DaymarkBackup`.
4. Implement pure engines:
   - `ScheduleEngine` (`daily`, `weekdays`, `interval`, `weekly_quota`)
   - `StreakEngine` (`currentStreak`, `longestStreak`, `totalCompletedDays`)
   - `AnalyticsEngine` (`consistencyRate`, `dailyCompletionSummary`, `heatmapMatrix`, `trendSeries`)
   - `BackupCodec` (versioned JSON export/import validation)
5. Implement SQLite persistence (`HabitRepository`) backed by an explicit database URL (App Group container on iOS, temporary/in-memory URL in tests) with schema migrations and atomic `UNIQUE(habit_id, log_date)` upserts.

### Verification
- `swift test` inside `Packages/DaymarkCore` passes 100% of unit tests:
  - `LocalDateKeyTests` (month/year rollovers, leap days, DST)
  - `ScheduleEngineTests` (all schedule types, `startDate` boundaries)
  - `StreakEngineTests` (weekend/unscheduled skip, incomplete `today` preserving active streak, missed `yesterday` resetting streak, retroactive edits)
  - `HabitRepositoryTests` & `BackupRoundTripTests` (migration, upsert idempotency, export → wipe → import).

---

## Phase 1 — Xcode Project, Design Tokens & App Shell
**Goal:** Create `ios/Daymark.xcodeproj` with minimal SwiftUI design infrastructure and navigation shell.

### Deliverables
1. Create Xcode project (`Daymark` app target + `DaymarkWidgets` extension target + `DaymarkTests` + App Group capability `group.<bundle-id>.daymark`), linking `Packages/DaymarkCore`.
2. Add semantic color assets in `Assets.xcassets/Colors/` (`PrimaryBackground` OLED black, `SecondaryBackground` `#24272D`, `TertiaryBackground` `#16181D`, `Outline`, `PrimaryText`, `SubtitleText`, `EvenLighterText`, `AccentLime` `#C4F36B`, `AlertRed`, `WarningAmber`) + `Color+Daymark.swift` (24-color palette + `nextHabitColour(used:)`).
3. Implement `Font+App.swift` (`SF Pro Rounded` default + `AppFont` stored in App Group `UserDefaults`), `HapticsManager.swift`, and `View+Extensions.swift` (`glassBackground`, `tabHeader`, `bottomBar`, `tabBarClearance`).
4. Implement signature reusable UI components following clean iOS-native conventions:
   - `CustomTabBar` (4 tabs: `Today`, `Insights`, `History`, `Settings` + center floating `+` capsule with tap + long-press quick menu)
   - `RingView`
   - `ToastWindow` / `Toasts.shared`
   - `InsightsSummaryBlockView`
5. Implement `DaymarkStore` (`@Observable` / `@MainActor` store wrapping `HabitRepository`, reloading automatically on `scenePhase == .active` and calling `WidgetCenter.shared.reloadAllTimelines()` after mutations).

### Verification
- `xcodebuild build` succeeds for iOS Simulator.
- App launches into OLED-dark 4-tab shell with floating `+` capsule and top toast overlay.

---

## Phase 2 — Today Dashboard, Habit Editor & Core Check-Ins (MVP)
**Goal:** Deliver the complete daily tracking loop for checkbox, numeric, and duration habits.

### Deliverables
1. **`TodayView`:**
   - Date kicker + `Today.` header + Manage Habits button.
   - Daily progress card (`RingView`, percentage `.monospacedDigit()`, `X/Y completed`, status copy, rest-day empty state).
   - Scheduled habit rows with `30×30` tinted squircle icon badges, streak pill, one-tap toggle for `checkbox` habits, and tap-to-open `NumericStepperSheet` (`+1`, `+5`, `+15`, custom keypad, `Mark Complete`) for `numeric` / `duration` habits.
   - Swipe / context actions (`Edit`, `Skip Today`, `Pause`).
2. **`HabitEditorSheet` & `HabitsCatalogView`:**
   - Create/edit habits with name, category, tracking type, target & unit, color picker (auto-seeded via `nextHabitColour`), SF Symbol picker, start date, and schedule (`daily`, `weekdays`, `interval`, `weekly_quota`).
   - Pause, resume, archive, reorder, and delete habits.

### Verification
- Simulator & UI walkthrough: create checkbox, numeric, and duration habits → complete/increment on `TodayView` → force-quit & relaunch → state persists via App Group SQLite.

---

## Phase 3 — Insights, History & Settings
**Goal:** Deliver schedule-aware analytics, retroactive log correction, and local-first settings/backup.

### Deliverables
1. **`InsightsView`:**
   - Timeframe switcher (`7D`, `30D`, `90D`, `All`) driven by `Equatable` `DashboardKey` + `.task(id:)` debounce.
   - Summary blocks (`InsightsSummaryBlockView`), calendar completion heatmap (`AccentLime` intensity steps), daily completion trend chart (Swift `Charts`), and per-habit streak/consistency list.
2. **`HistoryView`:**
   - Calendar month/week picker back to earliest `startDate`.
   - Retroactive toggle/edit for any past date, updating `HabitRepository` and triggering immediate streak & widget recalculation.
3. **`SettingsView` & Subviews:**
   - Grouped sections in native grouped cards: Theme, Font (`SF Pro Rounded` / `SF Pro`), Haptics (`None` / `Subtle` / `Crisp`), Face ID App Lock (`LocalAuthentication`), Week Start Day, JSON Backup Export (`ShareLink`) & Import, and Erase All Data.

### Verification
- Editing a past log in `HistoryView` immediately updates `InsightsView` streaks and consistency %.
- JSON backup export → erase all data → import backup restores all habits, schedules, and logs identically.

---

## Phase 4 — WidgetKit, Interactive App Intents, Control Center & Reminders
**Goal:** Make Lock Screen, Home Screen, Control Center widgets, and local reminders first-class.

### Deliverables
1. **Widgets (`DaymarkWidgets`):**
   - `LockSummaryWidget` (`accessoryCircular` completion gauge + `accessoryRectangular` next habits list).
   - `TodayHabitsWidget` (`systemMedium`: date, %, up to 4 interactive habit rows).
   - `WeeklyOverviewWidget` (`systemLarge`: `M T W T F S S` consistency strip, streak, weekly %, and today's rows).
   - Timeline providers with `00:00:01` midnight rollover entries + `QuickCheckInFeedback` brief checkmark state.
2. **Interactive `AppIntents` (`HabitIntents.swift`):**
   - `ToggleHabitIntent(habitId:)` writing directly to `HabitRepository` in the App Group container and reloading widget timelines without launching the app.
   - `OpenHabitIntent(habitId:)` / deep links (`daymark://today`, `daymark://habit/<id>`) for numeric/duration quick entry.
   - `@available(iOS 18.0, *)` `QuickCheckInControl` (`ControlWidget`) for Control Center / Lock Screen / Action Button.
3. **Local Reminders (`ReminderScheduler.swift`):**
   - `UNUserNotificationCenter` scheduling for fixed-time (`HH:mm` on scheduled weekdays) and bounded interval reminders (respecting iOS's 64-pending-notification limit).
   - Deterministic cancel & reschedule on habit edit, pause, archive, delete, or backup restore.
   - Permission state UI in Settings + Habit editor with iOS Settings deep-link fallback.

### Verification
- Force-quit DAYMARK → tap a checkbox habit on `TodayHabitsWidget` → widget updates immediately → reopen DAYMARK → `TodayView` reflects completion.
- Pause/delete a habit with active reminders → verify pending OS notifications for that habit are cleared.

---

## Phase 5 — Polish, Edge-Case Hardening & Device Installation
**Goal:** Finalize iPhone ergonomics, tests, and install on personal iPhone.

### Deliverables
1. Layout & Dynamic Type audit across iPhone SE, iPhone 16, and iPhone 16 Pro Max (Dynamic Island, safe areas, `prefers-reduced-motion`).
2. `DaymarkUITests` covering primary flows (habit creation, today check-in, history edit, backup restore).
3. Personal iPhone build & install via Xcode (and optional TestFlight archive).

### Verification
- All unit tests (`DaymarkCoreTests`), app tests (`DaymarkTests`), and UI tests (`DaymarkUITests`) pass.
- Physical iPhone verification: offline check-ins, midnight widget reset, killed-app widget toggles, and Face ID lock.
