# DAYMARK — Architecture Decision Records (ADR)

---

## ADR-001: 100% Native iOS (SwiftUI + WidgetKit) Over Angular + Capacitor

- **Status:** Accepted
- **Context:** The initial ChatGPT blueprint proposed Angular + Capacitor + a native SwiftUI/WidgetKit layer. However, DAYMARK is personal iPhone-only software where Home Screen widgets, Lock Screen gauges, Control Center widgets, tactile gestures, and zero-lag check-ins are the core product.
- **Decision:** Build exclusively as a **100% native iOS app** in Swift and SwiftUI (`iOS 17.0+`, with `iOS 18+` `ControlWidget` support), adopting restrained native iOS UI and engineering patterns.
- **Consequences:**
  - *Pros:* Eliminates the WebView-to-Swift bridge and split-brain storage sync; enables shared Swift domain code (`DaymarkCore`) across app, widgets, and `AppIntents`; unlocks `SF Pro Rounded`, native `Charts`, `LocalAuthentication`, `RingView` animations, and `ControlWidget`.
  - *Cons:* iOS-only (no web browser or Android client), and requires Xcode for simulator/device builds.

---

## ADR-002: OLED Black Theme (`#08090B` / `#C4F36B`) Combined with native iOS patterns Simplicity

- **Status:** Accepted
- **Context:** The ChatGPT concept introduced a crisp OLED black + muted lime (`#C4F36B`) aesthetic. Minimal native iOS patterns emphasize proven ergonomics: continuous-corner cards (`style: .continuous`), a floating 4-tab bar with a center `+` capsule, `SF Pro Rounded` typography, tinted squircle icon badges, and floating top glass toasts.
- **Decision:** Combine **DAYMARK's OLED dark + `#C4F36B` color tokens** with **clean iOS-native component simplicity and interaction grammar** (`CustomTabBar`, `RingView`, `ToastWindow`, `InsightsSummaryBlockView`, grouped `SettingsView`).
- **Consequences:**
  - *Pros:* Distinct personal-product visual identity without generic fitness-app clutter or heavy chrome; high contrast and battery efficiency on OLED iPhone displays.
  - *Cons:* Requires maintaining custom semantic color assets rather than relying solely on stock iOS grouped list styling.

---

## ADR-003: Shared App Group SQLite (`GRDB.swift`) Over CoreData or `UserDefaults` JSON

- **Status:** Accepted
- **Context:** `DaymarkWidgets` interactive `AppIntents` execute in the widget extension process while the main app may be suspended or terminated. CloudKit mirroring is optional in DAYMARK, which deliberately omits iCloud/cloud sync in v1 to stay 100% local-first.
- **Decision:** Store a single **SQLite database** inside the App Group container (`group.com.akashnehere.daymark/daymark.sqlite`, with `Application Support/Daymark/daymark.sqlite` fallback when unprovisioned), accessed via a thread-safe `HabitRepository` (direct SQLite3 C API in WAL mode, versioned `PRAGMA user_version` migrations v1–v3) inside `DaymarkCore`.
- **Consequences:**
  - *Pros:* Simple deterministic SQL migrations, atomic `UNIQUE(habit_id, log_date)` upserts (`INSERT ... ON CONFLICT DO UPDATE`), safe concurrent reads/writes between app and widget extension via SQLite WAL + file coordination, and instant `:memory:` database testing.
  - *Cons:* If iCloud sync is ever desired in a future v2, an explicit sync layer or migration to CloudKit would need to be added later.

---

## ADR-004: Derived Streak & Consistency Engine Over Mutable Streak Counters

- **Status:** Accepted
- **Context:** Incrementing/decrementing a stored `current_streak` column breaks easily when a user edits yesterday's log in `History`, pauses a habit, changes scheduled weekdays, or skips unscheduled days.
- **Decision:** Compute `currentStreak`, `longestStreak`, and `consistencyRate` dynamically as **pure functions** of `(Habit, HabitSchedule, [HabitLog], referenceDate)` in `StreakEngine` and `AnalyticsEngine`.
- **Consequences:**
  - *Pros:* Retroactive history edits, schedule modifications, and timezone/day rollovers are always 100% consistent with zero stale-counter bugs.
  - *Cons:* Linear scan over a habit's logs when computing stats; negligible cost for personal habit scale (thousands of rows compute in `< 1ms` in Swift), mitigated further by `DashboardKey` memoization.

---

## ADR-005: Local Calendar Date Keys (`YYYY-MM-DD`) Over UTC Timestamps for `log_date`

- **Status:** Accepted
- **Context:** Storing a UTC `Date` for a habit's day key shifts logs across day boundaries when the user travels across timezones or crosses Daylight Saving Time.
- **Decision:** Represent every calendar day in `Habit.startDate` and `HabitLog.logDate` as a value-type `LocalDateKey` (`"YYYY-MM-DD"` formatted from local `Calendar.current` year/month/day components), while storing event audit timestamps (`createdAt`, `updatedAt`, `completedAt`) as ISO-8601 UTC strings.
- **Consequences:**
  - *Pros:* Lexicographically sortable in SQLite (`ORDER BY log_date DESC`), zero midnight/timezone shift bugs, and simple `UNIQUE(habit_id, log_date)` constraints.
  - *Cons:* Requires explicit date arithmetic helpers on `LocalDateKey` rather than raw `TimeInterval` addition (`+ 86400`), which is encapsulated and unit-tested in `LocalDateKey`.

---

## ADR-006: `DaymarkCore` Local Swift Package for Host-Independent Unit Testing

- **Status:** Accepted
- **Context:** Full iOS Xcode UI/Simulator builds are slower than running pure Swift tests, and `swift test` can run directly on macOS without booting an iOS Simulator.
- **Decision:** Extract all models, `LocalDateKey`, `ScheduleEngine`, `StreakEngine`, `AnalyticsEngine`, `BackupCodec`, and `HabitRepository` into a local Swift Package (`Packages/DaymarkCore`) supporting both `.iOS(.v17)` and `.macOS(.v14)`.
- **Consequences:**
  - *Pros:* Sub-second TDD loop via `swift test` for all critical scheduling, streak, SQLite, and backup logic; clean separation between business logic and SwiftUI views.
  - *Cons:* Minor `Package.swift` dependency management alongside `Daymark.xcodeproj`.

---

## ADR-007: Dark-Flagged CloudKit Sync + Rolling Local & Files Auto-Backup

- **Status:** Accepted
- **Context:** Users should not lose habit history across app reinstalls or device changes, yet Apple restricts `CloudKit` (`com.apple.developer.icloud-services`) and `App Groups` entitlements to paid Apple Developer Program accounts (blocking Xcode personal-team builds on physical devices).
- **Decision:** Keep `CloudKit` disabled behind a compile/code toggle (`SyncConfiguration.activeMode = .local`, switchable to `.iCloud` or `-DDAYMARK_ICLOUD_SYNC`) while enabling automatic rolling local JSON snapshots (`AutoBackupService`, max 10 snapshots) and optional user-granted Files / iCloud Drive folder mirroring (`DataSyncManager` security-scoped bookmark).
- **Consequences:**
  - *Pros:* Automatic off-device iCloud Drive folder backups work immediately with a free Xcode Personal Team; switching to native CloudKit later requires flipping one line in `SyncConfiguration.swift` and enabling the iCloud capability in Xcode.
  - *Cons:* When running in `.local` mode across multiple devices, users pick a shared iCloud Drive folder and restore snapshots manually rather than automatic silent CloudKit merge.
