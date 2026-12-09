# DAYMARK — Low-Level Design (LLD)

Detailed module, type, and implementation blueprint for `DaymarkCore`, `Daymark` (SwiftUI App), and `DaymarkWidgets` (WidgetKit + App Intents).

---

## 1. Module 1: `DaymarkCore` (Swift Package)

### 1.1 `LocalDateKey` (`Sources/DaymarkCore/Engine/LocalDateKey.swift`)
Value type representing a calendar day in the user's local calendar without timezone drift:
```swift
public struct LocalDateKey: Hashable, Codable, Comparable, Sendable {
    public let rawValue: String // "YYYY-MM-DD"

    public init(date: Date = .now, calendar: Calendar = .current)
    public init?(rawValue: String)
    public func toDate(calendar: Calendar = .current) -> Date?
    public func addingDays(_ delta: Int, calendar: Calendar = .current) -> LocalDateKey
    public var isoWeekday: Int // 1 = Monday ... 7 = Sunday
    public static func daysBetween(_ from: LocalDateKey, _ to: LocalDateKey, calendar: Calendar = .current) -> Int
    public static func < (lhs: LocalDateKey, rhs: LocalDateKey) -> Bool
}
```
- **Formatting/Parsing:** Uses integer `year`, `month`, `day` extraction (`Calendar.dateComponents([.year, .month, .day], from: date)`) instead of `DateFormatter` string round-trips in hot loops.

### 1.2 Domain Models (`Sources/DaymarkCore/Models/`)
- `TrackingType`: `enum TrackingType: String, Codable, Sendable { case checkbox, numeric, duration }`
- `HabitStatus`: `enum HabitStatus: String, Codable, Sendable { case active, paused, archived }`
- `ScheduleType`: `enum ScheduleType: String, Codable, Sendable { case daily, weekdays, interval, weeklyQuota = "weekly_quota" }`
- `LogStatus`: `enum LogStatus: String, Codable, Sendable { case pending, partial, completed, skipped }`
- `Habit`, `HabitSchedule`, `HabitLog`, `HabitCategory`, `Reminder`, `DaymarkBackup` (`schemaVersion: Int`, `exportedAt: Date`, arrays of all records).

### 1.3 Pure Engines (`Sources/DaymarkCore/Engine/`)

#### `ScheduleEngine`
```swift
public enum ScheduleEngine {
    public static func isScheduled(
        habit: Habit,
        schedule: HabitSchedule,
        on date: LocalDateKey
    ) -> Bool
}
```
- Returns `false` if `date < habit.startDate` or `habit.status != .active`.
- `.daily`: `true`.
- `.weekdays`: `schedule.daysOfWeek.contains(date.isoWeekday)`.
- `.interval`: `let diff = LocalDateKey.daysBetween(habit.startDate, date); return diff >= 0 && (diff % max(1, schedule.intervalDays ?? 1)) == 0`.
- `.weeklyQuota`: Every day in an active week is eligible to log toward the weekly quota (`weeklyTarget`), while streak/consistency evaluates completed weeks or quota attainment.

#### `StreakEngine`
```swift
public struct HabitStreakSummary: Equatable, Sendable {
    public let currentStreak: Int
    public let longestStreak: Int
    public let totalCompletedDays: Int
}

public enum StreakEngine {
    public static func summarize(
        habit: Habit,
        schedule: HabitSchedule,
        logsByDate: [LocalDateKey: HabitLog],
        today: LocalDateKey
    ) -> HabitStreakSummary
}
```
- **Current streak walk:**
  - Starts at `cursor = today`.
  - If `today` is scheduled and `logsByDate[today]?.isCompleted(for: habit) != true`, does **not** break; moves `cursor = today.addingDays(-1)` before counting. (Skipped logs do not break the streak and do not increment `currentStreak`.)
  - Walks backward down to `habit.startDate`:
    - Unscheduled day → skip.
    - Scheduled + `skipped` → skip.
    - Scheduled + `completed` → `streak += 1`.
    - Scheduled + missed (`pending`/`partial`/absent) → break loop.

#### `AnalyticsEngine`
```swift
public struct DailyProgressSnapshot: Equatable, Sendable {
    public let date: LocalDateKey
    public let scheduledCount: Int
    public let completedCount: Int
    public var completionRatio: Double { scheduledCount == 0 ? 0 : Double(completedCount) / Double(scheduledCount) }
    public var percentageInt: Int { Int((completionRatio * 100).rounded()) }
}
```
- `computeDailySnapshot(...)`: Returns `DailyProgressSnapshot` + ordered `[TodayHabitItem]` (`habit`, `schedule`, `log`, `streak`).
- `computeConsistency(habits:schedules:logs:from:to:)`: Calculates `completedOpportunities / scheduledOpportunities` across all habits in range.
- `computeHeatmap(from:to:...)`: Produces `[HeatmapCell(date: LocalDateKey, ratio: Double, level: Int)]` (`level 0...4`) for the Insights calendar grid.

### 1.4 `HabitRepository` (`Sources/DaymarkCore/Storage/HabitRepository.swift`)
- Opens SQLite at `AppGroupContainer.databaseURL` (`WAL` mode + `busy_timeout = 5000ms` so concurrent app + widget access never fails with `SQLITE_BUSY`).
- **Migrations (`DatabaseMigrator`):**
  - `v1_initial`: Creates `habit_category`, `habit`, `habit_schedule`, `habit_log`, `reminder`, `app_setting`, and indexes.
- **Core Methods:**
  - `fetchDashboardData() throws -> DaymarkSnapshot` (all categories, habits, schedules, logs, reminders).
  - `upsertHabit(_ habit: Habit, schedule: HabitSchedule, reminder: Reminder?) throws` (single transaction).
  - `setHabitStatus(id: UUID, status: HabitStatus) throws`
  - `deleteHabit(id: UUID) throws`
  - `upsertLog(habitId: UUID, date: LocalDateKey, value: Double, status: LogStatus?) throws -> HabitLog`
    - Automatically derives `status`: if explicit `.skipped`, keeps `.skipped`; else if `value >= habit.targetValue` → `.completed` (sets `completedAt = .now`), else if `value > 0` → `.partial`, else `.pending`.
  - `toggleCheckboxHabit(habitId: UUID, date: LocalDateKey) throws -> HabitLog` (used by both `TodayView` and `ToggleHabitIntent`).
  - `exportBackup() throws -> DaymarkBackup` / `importBackup(_ backup: DaymarkBackup, replaceExisting: Bool) throws`.

---

## 2. Module 2: `Daymark` App Target

### 2.1 `DaymarkStore` (`App/DaymarkStore.swift`)
`@Observable @MainActor final class DaymarkStore`:
- Holds `habits: [Habit]`, `schedules: [UUID: HabitSchedule]`, `logsByHabit: [UUID: [LocalDateKey: HabitLog]]`, `reminders: [UUID: Reminder]`, `categories: [HabitCategory]`, `todayKey: LocalDateKey`.
- **Action Methods:**
  - `refreshFromDisk()` — called on init and whenever `scenePhase == .active` (reconciles any changes made from widgets while app was closed).
  - `toggleCheckbox(habitId: UUID, on date: LocalDateKey)` — optimistic UI update → `repository.toggleCheckboxHabit` → `HapticsManager.impact(...)` → `WidgetCenter.shared.reloadAllTimelines()`.
  - `updateProgress(habitId: UUID, on date: LocalDateKey, value: Double, status: LogStatus?)` — persists numeric/duration progress, fires toast `.done("Target reached")` on completion transition, reloads widgets.
  - `saveHabit(...)` / `pauseHabit(...)` / `deleteHabit(...)` — persists + calls `ReminderScheduler.sync(for:)` + reloads widgets.

### 2.2 Dime-Inspired UI Components (`Components/` & `Utilities/`)
- **`Color+Daymark.swift`:** `Color(hex:)`, `toHex()`, semantic colors (`PrimaryBackground`, `SecondaryBackground`, `TertiaryBackground`, `Outline`, `PrimaryText`, `SubtitleText`, `EvenLighterText`, `AccentLime`, `AlertRed`, `WarningAmber`), and `habitColorArray` + `nextHabitColour(used:)`.
- **`Font+App.swift`:** `AppFont` enum backed by App Group `UserDefaults`, `Font.app(_ style:weight:)` and `Font.app(size:weight:)`.
- **`View+Extensions.swift`:** `glassBackground(in:tint:interactive:fallback:)`, `tabHeader`, `bottomBar`, `tabBarClearance()`, `diagnosedSheet(...)`.
- **`CustomTabBar.swift`:**
  - 4 tab buttons (`Today`, `Insights`, `History`, `Settings`) + center `65×38` `+` capsule with `glassBackground` + `LongPressGesture(minimumDuration: 0.35)` popover (`New Habit`, `Quick Log`).
- **`ToastWindow.swift`:** `Toasts.shared` + `ToastCapsule` floating at the top safe-area inset.
- **`RingView.swift`:** Animated circular progress ring (`lineCap: .round`, `-90°` rotation).
- **`NumericStepperSheet.swift`:** Compact sheet (`presentationDetents([.height(340)])`) showing current progress vs. target, quick increment chips (`+1`, `+5`, `+15`, or unit-tuned increments like `+250 ml` / `+10 min`), custom numeric keypad (`dimeApp` `NumberPad` inspiration), and `Mark Complete` primary button in `AccentLime`.

### 2.3 `InsightsView` Performance Pattern
- Uses `struct InsightsDashboardKey: Equatable { let timeframe: InsightsTimeframe; let firstWeekday: Int; let dataVersion: Int }` + `.task(id: dashboardKey)` with a `200ms` debounce sleep before computing `AnalyticsEngine` summaries off the main render pass.

### 2.4 `ReminderScheduler` (`Services/ReminderScheduler.swift`)
- Wraps `UNUserNotificationCenter.current()`.
- `sync(habit: Habit, schedule: HabitSchedule, reminder: Reminder?) async`:
  1. Cancels all `reminder.notificationIds`.
  2. Returns early if `!reminder.enabled` or `habit.status != .active`.
  3. If `mode == .fixedTime`: schedules repeating `UNCalendarNotificationTrigger` per scheduled weekday (or daily if `.daily`).
  4. If `mode == .interval`: expands `[windowStart ... windowEnd]` by `intervalHours` into bounded daily calendar triggers (capped to respect iOS's 64-pending-notification limit across all habits).
  5. Saves generated request IDs back to `reminder.notificationIdsJson`.

---

## 3. Module 3: `DaymarkWidgets` Extension

### 3.1 `DaymarkTimelineProvider`
- Reads `HabitRepository(url: AppGroupContainer.databaseURL)` directly.
- Builds:
  - `entryNow`: current `LocalDateKey`, `DailyProgressSnapshot`, top pending/ordered habits, weekly `M..S` dots, and `QuickCheckInFeedback.recentHabitId`.
  - `entryFeedbackClear` *(if recent tap within 2s)*: clears brief check-in highlight.
  - `entryMidnight`: scheduled at `Calendar.current.startOfDay(for: .now.addingTimeInterval(86400)).addingTimeInterval(1)` so widget resets to `0%` automatically at `00:00:01`.
- Returns `Timeline(entries: entries, policy: .never)` (manual reloads occur on every app/widget mutation, plus the midnight entry handles day rollover).

### 3.2 `HabitIntents.swift`
- `ToggleHabitIntent: AppIntent` (`@Parameter var habitId: String`):
  1. Resolves `UUID(uuidString: habitId)` and `LocalDateKey()`.
  2. Records `QuickCheckInFeedback.record(habitId)` in App Group `UserDefaults`.
  3. Calls `HabitRepository.toggleCheckboxHabit(habitId: id, date: today)`.
  4. Calls `WidgetCenter.shared.reloadAllTimelines()` and returns `.result()`.
- `OpenTodayIntent` & `QuickCheckInControl` (`@available(iOS 18.0, *) ControlWidget`): Opens `daymark://today` from Control Center, Lock Screen bottom corner, or iPhone Action Button.
