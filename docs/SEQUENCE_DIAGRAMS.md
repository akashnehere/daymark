# DAYMARK — Sequence Diagrams

Detailed component-level interactions for the six critical runtime operations.

---

## 1. One-Tap Checkbox Completion (`TodayView`)

```mermaid
sequenceDiagram
    actor User
    participant Row as HabitRowView
    participant Store as DaymarkStore
    participant Haptics as HapticsManager
    participant Repo as HabitRepository (SQLite)
    participant WK as WidgetCenter
    participant Toast as Toasts.shared

    User->>Row: Tap checkbox habit row
    Row->>Store: toggleCheckbox(habitId, date: todayKey)
    Store->>Store: Optimistic update in logsByHabit
    Store->>Haptics: impact(.light)
    Store->>Repo: toggleCheckboxHabit(habitId, todayKey)
    Repo-->>Store: Updated HabitLog (status: .completed)
    Store->>WK: reloadAllTimelines()
    alt All scheduled habits today are now completed
        Store->>Haptics: notify(.success)
        Store->>Toast: show(.done("All habits completed today"))
    end
```

---

## 2. Numeric / Duration Progress Entry (`NumericStepperSheet`)

```mermaid
sequenceDiagram
    actor User
    participant Row as HabitRowView
    participant Sheet as NumericStepperSheet
    participant Store as DaymarkStore
    participant Repo as HabitRepository (SQLite)
    participant WK as WidgetCenter
    participant Toast as Toasts.shared

    User->>Row: Tap numeric/duration row (e.g. "Drink 3L water")
    Row->>Sheet: Present sheet (current: 1.5, target: 3.0)
    User->>Sheet: Tap "+0.5" or enter value on keypad
    User->>Sheet: Tap Save / Complete
    Sheet->>Store: updateProgress(habitId, todayKey, value: 3.0)
    Store->>Repo: upsertLog(habitId, todayKey, value: 3.0)
    Repo-->>Store: HabitLog (status: .completed, completedAt: now)
    Store->>WK: reloadAllTimelines()
    Store->>Toast: show(.done("Drink 3L water completed"))
    Sheet-->>User: Dismiss sheet
```

---

## 3. Interactive Home Screen Widget Toggle (App Terminated) + Later Foreground Sync

```mermaid
sequenceDiagram
    actor User
    participant Widget as TodayHabitsWidget (WidgetKit)
    participant Intent as ToggleHabitIntent
    participant Defaults as AppGroup UserDefaults
    participant Repo as HabitRepository (AppGroup SQLite)
    participant WK as WidgetCenter
    participant App as DaymarkApp / DaymarkStore

    Note over App: App process is suspended or terminated
    User->>Widget: Tap checkbox button on Home Screen
    Widget->>Intent: perform() with habitId
    Intent->>Defaults: QuickCheckInFeedback.record(habitId, now)
    Intent->>Repo: toggleCheckboxHabit(habitId, LocalDateKey())
    Repo-->>Intent: Updated HabitLog
    Intent->>WK: reloadAllTimelines()
    Intent-->>Widget: return .result()
    WK->>Widget: Re-render entry (shows 2s check feedback + updated %)

    Note over User,App: Later, user opens DAYMARK app
    User->>App: Launch / Foreground app
    App->>App: onChange(of: scenePhase == .active)
    App->>Repo: fetchDashboardData()
    Repo-->>App: Latest snapshot including widget toggle
    App->>App: TodayView reflects completed habit immediately
```

---

## 4. Midnight Rollover (`00:00:01` Local Time)

```mermaid
sequenceDiagram
    participant OS as iOS WidgetKit Scheduler
    participant Provider as DaymarkTimelineProvider
    participant Repo as HabitRepository
    participant Engine as ScheduleEngine & StreakEngine
    participant View as Widget EntryView

    Note over Provider: Built during previous day's timeline generation
    OS->>View: Activate scheduled midnight entry (date: 00:00:01)
    OS->>Provider: Optional background timeline refresh
    Provider->>Repo: fetchDashboardData()
    Provider->>Engine: Evaluate habits scheduled for new LocalDateKey
    Note over Engine: Yesterday's incomplete check no longer counts as today; streaks re-evaluate if yesterday was missed
    Engine-->>Provider: Fresh DailyProgressSnapshot (0/N, 0%)
    Provider-->>OS: Return [entryNow, entryNextMidnight]
    OS->>View: Render fresh day on Lock Screen & Home Screen
```

---

## 5. Habit Schedule & Reminder Update

```mermaid
sequenceDiagram
    actor User
    participant Editor as HabitEditorSheet
    participant Store as DaymarkStore
    participant Repo as HabitRepository
    participant Notif as ReminderScheduler
    participant UN as UNUserNotificationCenter
    participant WK as WidgetCenter

    User->>Editor: Edit schedule (Mon-Fri) & reminder (07:00)
    User->>Editor: Tap Save
    Editor->>Store: saveHabit(habit, schedule, reminder)
    Store->>Repo: upsertHabit(habit, schedule, reminder)
    Store->>Notif: sync(habit, schedule, reminder)
    Notif->>UN: removePendingNotificationRequests(withIdentifiers: oldIds)
    alt Reminder enabled and habit.status == .active
        Notif->>UN: requestAuthorization (if .notDetermined)
        Notif->>UN: add(UNNotificationRequest) for each scheduled weekday
        Notif-->>Store: newNotificationIds
        Store->>Repo: updateReminderNotificationIds(newNotificationIds)
    end
    Store->>WK: reloadAllTimelines()
    Editor-->>User: Dismiss & show Toasts.done("Habit saved")
```

---

## 6. JSON Backup Export & Validated Restore

```mermaid
sequenceDiagram
    actor User
    participant Settings as SettingsBackupsView
    participant Store as DaymarkStore
    participant Codec as BackupCodec
    participant Repo as HabitRepository
    participant Notif as ReminderScheduler
    participant WK as WidgetCenter

    Note over User,Settings: Export Flow
    User->>Settings: Tap "Export Backup"
    Settings->>Store: exportBackupFile()
    Store->>Repo: exportBackup()
    Repo-->>Store: DaymarkBackup (schemaVersion: 1)
    Store->>Codec: encodePrettyJSON(backup)
    Codec-->>Settings: Temporary file URL (daymark-backup-YYYY-MM-DD.json)
    Settings-->>User: Present ShareLink / Files sheet

    Note over User,Settings: Restore Flow
    User->>Settings: Pick JSON file to import
    Settings->>Codec: decodeAndValidate(data)
    alt Invalid JSON or unsupported schemaVersion
        Codec-->>Settings: ValidationError
        Settings-->>User: Toasts.showProblem("Invalid backup file")
    else Valid DaymarkBackup
        Settings-->>User: Confirm replace summary (N habits, M logs)
        User->>Settings: Confirm Restore
        Settings->>Store: restoreBackup(backup)
        Store->>Repo: importBackup(backup, replaceExisting: true)
        Store->>Notif: resyncAllReminders()
        Store->>WK: reloadAllTimelines()
        Settings-->>User: Toasts.done("Backup restored")
    end
```
