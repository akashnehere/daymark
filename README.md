# DayMark

> **Build your everyday. Local first.**  
> Native SwiftUI iOS habit tracker (`iOS 17+`) built with an OLED black + `#C4F36B` lime aesthetic, `DaymarkCore` SQLite engine, Home/Lock Screen widgets, and sub-hour repeating reminders.

## Key Features

- **Today Check-Ins & Progress:** Animated daily completion ring (`RingView`), capsule habit progress bars (`LinearProgressBar`), animated checkpoints (`CheckpointView`), numeric/duration steppers, and tap-tab-to-scroll-top navigation.
- **Flexible Schedules & Sub-Hour Reminders:** Daily, specific weekdays, every-N-days interval, or weekly quota schedules paired with fixed-time or repeating minute-interval reminders (e.g., every `45m` for hydration or posture breaks within a custom daily time window).
- **Insights & Retroactive History:** Switchable `7D / 30D / 90D / All` consistency metrics, completion heatmaps (`7D / 30D / 90D`), `Charts` trend lines, and a retroactive History calendar.
- **Widgets & Quick Controls:** Home Screen `TodayHabitsWidget` (`AppIntents` direct toggle), `WeeklyOverviewWidget`, Lock Screen summary widgets, and Control Center quick check-in.
- **Local-First Privacy & Backups:** Face ID / Passcode App Lock, Lock Screen widget privacy mode, manual JSON export/restore (`BackupCodec`), automatic rolling snapshots (`AutoBackupService`), optional Files / iCloud Drive folder sync, and a dark-flagged CloudKit backend in `SyncConfiguration.swift`.

## Project Structure

- `Packages/DaymarkCore` — Pure Swift 6 package (Domain models, `LocalDateKey`, `ScheduleEngine`, `StreakEngine`, `AnalyticsEngine`, `ReminderTriggerPlanner`, `HabitRepository` SQLite3 store, `BackupCodec`, `AutoBackupService`, `SyncConfiguration`) + Swift Testing unit suite.
- `ios/Daymark` — Native SwiftUI iOS app (`Daymark` target).
- `ios/DaymarkWidgets` — WidgetKit + `AppIntents` extension (`DaymarkWidgets` target).
- `docs/` — Architecture, design, wireframes, ERD, ADRs, and App Store publishing guide.

## Development & Verification

```bash
# Run DaymarkCore unit tests
swift test --package-path Packages/DaymarkCore

# Build iOS Simulator (Debug)
xcodebuild -project ios/Daymark.xcodeproj \
  -scheme Daymark \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  CODE_SIGNING_ALLOWED=NO build
```

See [docs/README.md](./docs/README.md) for the full documentation index and [docs/APP_STORE_PUBLISHING.md](./docs/APP_STORE_PUBLISHING.md) for App Store Connect release steps.
