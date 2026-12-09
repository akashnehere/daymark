# DAYMARK — Entity-Relationship Diagram (ERD)

All persistent entities live in a single SQLite database (`daymark.sqlite`) inside the App Group shared container (`group.daymark.app`), complemented by lightweight key-value UI/widget preferences in App Group `UserDefaults`.

---

## 1. Entity-Relationship Diagram

```mermaid
erDiagram
    HABIT_CATEGORY ||--o{ HABIT : categorizes
    HABIT ||--|| HABIT_SCHEDULE : "has schedule"
    HABIT ||--o{ HABIT_LOG : "records daily"
    HABIT ||--o{ REMINDER : "triggers"

    HABIT_CATEGORY {
        TEXT id PK "UUID"
        TEXT name "e.g. Fitness, Learning, Health"
        TEXT color_hex "Default badge hex"
        TEXT symbol_name "SF Symbol"
        INTEGER sort_order "Display order"
    }

    HABIT {
        TEXT id PK "UUID"
        TEXT name "Required, max 60 chars"
        TEXT category_id FK "Nullable -> HABIT_CATEGORY.id"
        TEXT tracking_type "checkbox | numeric | duration"
        REAL target_value "1 for checkbox, >0 otherwise"
        TEXT unit "empty | litres | min | pages"
        TEXT color_hex "24-color palette hex"
        TEXT symbol_name "SF Symbol identifier"
        TEXT start_date "Local YYYY-MM-DD"
        TEXT status "active | paused | archived"
        INTEGER sort_order "Display and widget order"
        INTEGER pinned_for_widget "0 or 1"
        TEXT created_at "ISO-8601 UTC"
        TEXT updated_at "ISO-8601 UTC"
    }

    HABIT_SCHEDULE {
        TEXT id PK "UUID"
        TEXT habit_id FK "UNIQUE -> HABIT.id"
        TEXT schedule_type "daily | weekdays | interval | weekly_quota"
        TEXT days_of_week_json "JSON [1..7] (1=Mon..7=Sun)"
        INTEGER interval_days "Nullable (N >= 2)"
        INTEGER weekly_target "Nullable (1..7)"
    }

    HABIT_LOG {
        TEXT id PK "UUID"
        TEXT habit_id FK "-> HABIT.id"
        TEXT log_date "Local YYYY-MM-DD"
        REAL value "0/1 or accumulated amount"
        TEXT status "pending | partial | completed | skipped"
        TEXT completed_at "Nullable ISO-8601 UTC"
        TEXT updated_at "ISO-8601 UTC"
    }

    REMINDER {
        TEXT id PK "UUID"
        TEXT habit_id FK "-> HABIT.id"
        TEXT mode "fixed_time | interval"
        TEXT reminder_time "Nullable HH:mm"
        INTEGER interval_hours "Nullable legacy hours"
        INTEGER interval_minutes "Nullable (5..720 mins, v2)"
        TEXT window_start "Nullable HH:mm"
        TEXT window_end "Nullable HH:mm"
        INTEGER enabled "0 or 1"
        TEXT notification_ids_json "JSON [String] OS IDs"
    }

    APP_SETTING {
        TEXT key PK "Setting key"
        TEXT value_json "JSON-encoded setting"
        TEXT updated_at "ISO-8601 UTC"
    }
```

---

## 2. Constraints, Indexes & Integrity Rules

| Table | Constraint / Index | Purpose |
| --- | --- | --- |
| `habit` | `FOREIGN KEY(category_id) REFERENCES habit_category(id) ON DELETE SET NULL` | Deleting a category never deletes user habits or historical logs |
| `habit` | `INDEX idx_habit_status_order ON habit(status, sort_order)` | Fast `Today` and `Widget` active habit queries |
| `habit_schedule` | `UNIQUE(habit_id)` + `ON DELETE CASCADE` | Guarantees exact 1:1 schedule per habit |
| `habit_log` | `UNIQUE(habit_id, log_date)` + `ON DELETE CASCADE` | Enables idempotent `INSERT ... ON CONFLICT DO UPDATE` from both app & `ToggleHabitIntent` |
| `habit_log` | `INDEX idx_habit_log_date ON habit_log(log_date)` | Instant `Today` and `History` single-day lookups |
| `reminder` | `FOREIGN KEY(habit_id) REFERENCES habit(id) ON DELETE CASCADE` | Automatic cleanup; paired with `ReminderScheduler` notification cancellation |

---

## 3. SQLite DDL Reference

```sql
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

CREATE TABLE habit_category (
    id TEXT PRIMARY KEY NOT NULL,
    name TEXT NOT NULL,
    color_hex TEXT NOT NULL,
    symbol_name TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE habit (
    id TEXT PRIMARY KEY NOT NULL,
    name TEXT NOT NULL,
    category_id TEXT REFERENCES habit_category(id) ON DELETE SET NULL,
    tracking_type TEXT NOT NULL CHECK (tracking_type IN ('checkbox', 'numeric', 'duration')),
    target_value REAL NOT NULL CHECK (target_value > 0),
    unit TEXT NOT NULL DEFAULT '',
    color_hex TEXT NOT NULL,
    symbol_name TEXT NOT NULL,
    start_date TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('active', 'paused', 'archived')),
    sort_order INTEGER NOT NULL DEFAULT 0,
    pinned_for_widget INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE habit_schedule (
    id TEXT PRIMARY KEY NOT NULL,
    habit_id TEXT NOT NULL UNIQUE REFERENCES habit(id) ON DELETE CASCADE,
    schedule_type TEXT NOT NULL CHECK (schedule_type IN ('daily', 'weekdays', 'interval', 'weekly_quota')),
    days_of_week_json TEXT NOT NULL DEFAULT '[]',
    interval_days INTEGER,
    weekly_target INTEGER
);

CREATE TABLE habit_log (
    id TEXT PRIMARY KEY NOT NULL,
    habit_id TEXT NOT NULL REFERENCES habit(id) ON DELETE CASCADE,
    log_date TEXT NOT NULL,
    value REAL NOT NULL DEFAULT 0,
    status TEXT NOT NULL CHECK (status IN ('pending', 'partial', 'completed', 'skipped')),
    completed_at TEXT,
    updated_at TEXT NOT NULL,
    UNIQUE(habit_id, log_date)
);

CREATE TABLE reminder (
    id TEXT PRIMARY KEY NOT NULL,
    habit_id TEXT NOT NULL REFERENCES habit(id) ON DELETE CASCADE,
    mode TEXT NOT NULL CHECK (mode IN ('fixed_time', 'interval')),
    reminder_time TEXT,
    interval_hours INTEGER,
    interval_minutes INTEGER,
    window_start TEXT,
    window_end TEXT,
    enabled INTEGER NOT NULL DEFAULT 1,
    notification_ids_json TEXT NOT NULL DEFAULT '[]'
);

-- Migrations tracked via PRAGMA user_version (current: 3):
-- v1: Base tables + indexes
-- v2: Adds reminder.interval_minutes for sub-hour repeating reminders (e.g., every 45m)
-- v3: Deduplicates legacy exact-clone habit rows while preserving logged history

CREATE TABLE app_setting (
    key TEXT PRIMARY KEY NOT NULL,
    value_json TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE INDEX idx_habit_status_order ON habit(status, sort_order);
CREATE INDEX idx_habit_log_date ON habit_log(log_date);
```

---

## 4. Shared App Group `UserDefaults` Keys

Resolved via `AppGroupConfig.sharedDefaults` (`UserDefaults(suiteName: "group.com.akashnehere.daymark")` when the App Group container is provisioned, falling back cleanly to `UserDefaults.standard` when unprovisioned):

| Key | Type | Default | Used By |
| --- | --- | --- | --- |
| `appFont` | `Int` (`AppFont.rawValue`) | `0` (`SF Pro Rounded`) | App + Widgets |
| `colourScheme` | `Int` (`0=System, 1=Light, 2=Dark`) | `2` (`Dark` OLED) | App |
| `firstWeekday` | `Int` (`1=Sun, 2=Mon`) | `2` (`Monday`) | App + Large Widget |
| `haptics` | `Int` (`0=None, 1=Subtle, 2=Crisp`) | `1` (`Subtle`) | App |
| `appLockEnabled` | `Bool` | `false` | App |
| `appLockGracePeriod` | `Int` | `0` | App |
| `lockScreenPrivacy` | `Bool` | `false` | Lock Screen Widgets |
| `quickCheckInFeedback` | `Dictionary` (`habitId`, `timestamp`) | `nil` | `TodayHabitsWidget` / `WeeklyOverviewWidget` |
