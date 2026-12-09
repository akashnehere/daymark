# DAYMARK — High-Level Design (HLD)

> **Build your everyday. Local first.**  
> 100% Native iOS habit tracker combining **ChatGPT's OLED black + `#C4F36B` lime visual direction** with **`dimeApp`'s restrained iOS-centric simplicity and widget-first architecture**.

---

## 1. System Overview & What We Are Building

DAYMARK is a single-user, offline-first iOS application (`iOS 17.0+`, with `iOS 18+` Control Center support) built to make daily habit tracking effortless from three surfaces:
1. **The Main App (`Daymark`):** 4 focused tabs (**Today**, **Insights**, **History**, **Settings**) plus a floating center **`+` capsule button** (`dimeApp` `CustomTabBar` pattern) for rapid habit creation and quick logging.
2. **Home & Lock Screen Widgets (`DaymarkWidgets`):** Glanceable Lock Screen progress/next-habit widgets and interactive Home Screen widgets powered by `AppIntents` that can complete habits even when the main app is closed.
3. **Control Center / Action Button (`QuickCheckInControl`):** iOS 18+ `ControlWidget` for instant access to Today or a pinned habit check-in.

---

## 2. Design Synthesis: OLED Black + Dime Simplicity

| Dimension | Adopted from ChatGPT Blueprint | Adopted from `dimeApp` | Resulting DAYMARK Experience |
| --- | --- | --- | --- |
| **Palette** | OLED `#08090B` canvas, `#24272D` surface, `#C4F36B` muted lime accent | Semantic `PrimaryBackground` (`#000000` dark), `SecondaryBackground`, `TertiaryBackground`, `Outline`, `SubtitleText`, 24-color `nextHabitColour` palette | True OLED black (`#000000`/`#08090B`) canvas, elevated `#16181D` & `#24272D` cards with `1pt` `#2E313A` hairlines, and `#C4F36B` completion rings/toggles |
| **Navigation** | Today, Insights, History, Settings + Habits | 4 tabs flanking a floating capsule `+` button (`CustomTabBar`) + gradient bottom scrim | Clean 4-tab floating bar (`Today`, `Insights`, `History`, `Settings`) with central `+` capsule for New Habit / Quick Log |
| **Typography** | Clean tabular numerals for progress/streaks | `SF Pro Rounded` default via `Font.app(_:weight:)` stored in App Group `UserDefaults` | Warm, unmistakable iOS native numbers (`.monospacedDigit()`) across both app and widgets |
| **Feedback & Chrome** | Immediate 1-tap check-in, zero dialogs | `Toasts.shared` floating top glass capsule, `RingView`, `InsightsSummaryBlockView`, configurable haptics | Instant tactile check-in with `RingView` animation, subtle haptic pulse, and non-blocking top toast |
| **Platform** | Local-first iPhone focus | Pure SwiftUI + Core/AppGroup + WidgetKit + `AppIntents` + `ControlWidget` | 100% native iOS with zero WebView overhead and one App Group SQLite database |

---

## 3. High-Level Container Architecture

```mermaid
flowchart TB
    subgraph Device["iPhone (Local-First Sandbox)"]
        subgraph AppTarget["Daymark App Target (SwiftUI)"]
            UI["SwiftUI Views (Today, Insights, History, Settings, HabitEditor)"]
            Chrome["Dime-Inspired Chrome (CustomTabBar, ToastWindow, RingView)"]
            Store["DaymarkStore (@Observable @MainActor)"]
            Notif["ReminderScheduler (UNUserNotificationCenter)"]
            Auth["AppLockManager (LocalAuthentication / Face ID)"]
        end

        subgraph WidgetTarget["DaymarkWidgets Extension (WidgetKit)"]
            LockW["LockSummaryWidget (Circular & Rectangular)"]
            HomeW["TodayHabitsWidget & WeeklyOverviewWidget"]
            CtrlW["QuickCheckInControl (iOS 18+ ControlWidget)"]
            Intents["HabitIntents (ToggleHabitIntent, IncrementHabitIntent)"]
        end

        subgraph CorePkg["DaymarkCore Swift Package (Shared Logic & Persistence)"]
            Engines["Pure Engines (LocalDateKey, ScheduleEngine, StreakEngine, AnalyticsEngine)"]
            Repo["HabitRepository (GRDB / SQLite3)"]
            Backup["BackupCodec (Versioned JSON Export/Import)"]
        end

        subgraph AppGroup["App Group Shared Container (group.daymark.app)"]
            DB[("daymark.sqlite (Canonical Store)")]
            Prefs[("UserDefaults Suite (AppFont, Haptics, WidgetFeedback)")]
        end

        OSNotif["iOS UNUserNotificationCenter"]
        WKCenter["WidgetCenter.shared"]
    end

    UI --> Store
    Chrome --> UI
    Store --> Engines
    Store --> Repo
    Store --> Backup
    Store --> Notif
    Auth --> UI

    LockW --> Engines
    LockW --> Repo
    HomeW --> Engines
    HomeW --> Repo
    Intents --> Repo
    Intents --> Prefs
    Intents --> WKCenter

    Repo --> DB
    Store --> Prefs
    Store --> WKCenter
    Notif --> OSNotif
```

---

## 4. Major Component Responsibilities & Interactions

1. **`DaymarkCore` (Shared Local Swift Package):**
   - Owns all domain models (`Habit`, `HabitSchedule`, `HabitLog`, `Reminder`, `DaymarkBackup`), pure date/schedule/streak/analytics engines, JSON backup codec, and `HabitRepository`.
   - Has **zero UIKit/SwiftUI dependency** so all business rules can be tested directly on macOS via `swift test` and shared identically by both `Daymark` and `DaymarkWidgets`.
2. **App Group Container (`group.daymark.app`):**
   - Stores `daymark.sqlite` (single source of truth) and shared `UserDefaults` (`AppFont`, `firstWeekday`, `haptics`, `colourScheme`, `QuickCheckInFeedback`).
3. **`Daymark` App Target:**
   - Wraps `HabitRepository` in an `@Observable @MainActor` `DaymarkStore`.
   - On every habit mutation or retroactive history edit: writes to `HabitRepository`, syncs `ReminderScheduler` if schedules/reminders changed, triggers `HapticsManager`, shows a brief `Toasts.shared` banner if appropriate, and calls `WidgetCenter.shared.reloadAllTimelines()`.
   - On `scenePhase == .active`: reloads state from `HabitRepository` so any check-ins performed from Home Screen widgets while the app was backgrounded or killed appear immediately.
4. **`DaymarkWidgets` Extension:**
   - Reads `daymark.sqlite` directly via `HabitRepository` to build timeline entries (with an automatic `00:00:01` midnight rollover entry).
   - `ToggleHabitIntent` mutates `daymark.sqlite` directly, writes a 2-second visual tick marker into `QuickCheckInFeedback` (`dimeApp` `QuickAddWidget` pattern), and returns `.result()` so WidgetKit updates in place without opening the app.

---

## 5. Cross-Cutting Concerns

- **Time & Calendar Safety:** Every daily record uses `LocalDateKey` (`YYYY-MM-DD` in `Calendar.current`), preventing UTC offset bugs when traveling or crossing DST.
- **Privacy & Biometrics:** Optional Face ID / Touch ID lock (`AppLockManager` with configurable grace period, inspired by `dimeApp`'s `AppLockGracePeriod`) protects app launch while keeping Lock Screen widgets configurable for privacy.
- **Data Portability:** Full versioned JSON backup export (`ShareLink`) and validated restore (`BackupCodec`) ensure zero lock-in and painless device migration.
