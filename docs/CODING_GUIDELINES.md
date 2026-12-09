# DAYMARK — Coding Guidelines & UI Conventions

> Adapted for **DAYMARK** (100% native iOS in Swift / SwiftUI) from the architectural, styling, and testing patterns in `dimeApp` (`rafsoh/dimeApp`).

---

## 1. Visual Design System & Color Tokens

### Semantic Color Palette (OLED Dark Primary)
Define all semantic colors in `Assets.xcassets/Colors/` with explicit Dark (OLED) and Light appearances, accessed via `Color.<Token>` static properties (matching `dimeApp/Utilities/Color.swift`):

| Token | Dark (OLED) | Light (Optional) | Role |
| --- | --- | --- | --- |
| `PrimaryBackground` | `#000000` / `#08090B` | `#FFFFFF` | Root screen canvas |
| `SecondaryBackground` | `#24272D` | `#F6F6F6` | Elevated cards, sheets, habit rows |
| `TertiaryBackground` | `#16181D` | `#ECEEF2` | Inset summary blocks, inactive progress tracks |
| `Outline` | `#2E313A` | `#E5E7EB` | 1pt–1.3pt continuous borders & subtle dividers |
| `PrimaryText` | `#FFFFFF` | `#010101` | Titles, habit names, primary numbers |
| `SubtitleText` | `#8E8E93` | `#6B7280` | Units, schedule metadata, section headers |
| `EvenLighterText` | `#6B7280` | `#9CA3AF` | Empty hints, secondary captions |
| `AccentLime` | `#C4F36B` | `#4D7C0F` | Completed state, active rings, positive consistency |
| `AlertRed` | `#FE473A` | `#DC2626` | Destructive actions & validation problem toasts |
| `WarningAmber` | `#F59E0B` | `#D97706` | Partial progress / due reminder indicators |

### Curated Habit Palette
- Provide a fixed 24-color hex palette (`Color.habitColorArray`) with `Color.nextHabitColour(used:)` (matching `Color.nextExpenseColour(used:)`), plus `Color(hex:)` and `toHex()` helpers so new habits auto-pick an unused, harmonious color.

---

## 2. Typography (`Font.app` Pattern)

Follow `dimeApp/Utilities/FontExtension.swift`:
- Store the user's font choice (`AppFont` enum: `.sfProRounded` default, `.sfPro`, optional bundled accessible/display fonts) in the **shared App Group `UserDefaults`** (`suiteName: "group.<bundle-id>.daymark"`) so the main app and WidgetKit extension render identical typography.
- Never scatter raw `.font(.system(...))` calls across feature views. Use centralized helpers:
  - `Font.app(_ style: Font.TextStyle, weight: Font.Weight? = nil)` — Dynamic Type–scaled text.
  - `Font.app(size: CGFloat, weight: Font.Weight = .regular)` — Fixed-size numeric/widget typography.
- Apply `.monospacedDigit()` on all dynamic percentages, streaks, durations, and numeric counters to prevent layout jitter during live increments.

---

## 3. Core UI Components & Layout Conventions

### Floating Custom Tab Bar + Center `+` Capsule (`CustomTabBar.swift` Pattern)
- Hide the stock `UITabBar` on standard iPhone layouts (or adapt cleanly on iPad/iOS 26+ sidebars) and render a floating bottom bar:
  - Left tabs: **Today**, **Insights**
  - Center action: **Floating Capsule `+` button** (`65×38`, `glassBackground(in: Capsule())`, light haptic tap → New Habit / Quick Check-In sheet; medium haptic long-press → quick-action popover).
  - Right tabs: **History**, **Settings**
- Fade content smoothly underneath with a `LinearGradient` scrim into `PrimaryBackground`, and apply a reusable `.tabBarClearance()` `ViewModifier` on scroll views so content clears the floating bar cleanly.
- Switch tabs via `withTransaction` (`disablesAnimations = true`) to prevent unintended layout slide animations between tabs.

### Continuous Surfaces & Cards (`InsightsSummaryBlock.swift`, `Ring.swift` Pattern)
- Always use `RoundedRectangle(cornerRadius: ..., style: .continuous)` (`12` for inset summary blocks, `16` for primary cards, `20` for floating toasts/sheets).
- Use `30×30` tinted squircle icon badges (`color.opacity(0.23)` background inside `RoundedRectangle(cornerRadius: 10, style: .continuous)`).
- Progress rings use `RingView` (background track circle + `.trim(from: 0, to: clampedPercent)` with `StrokeStyle(lineWidth: ..., lineCap: .round)` rotated `-90°`).
- Interactive rows set `.contentShape(Rectangle())` so the entire card/row area is tappable (`>= 44pt` height).

### Floating Top Toast Capsule (`Toast.swift` Pattern)
- Centralize transient feedback in a `Toasts.shared` observable manager rendered in a single top safe-area overlay (`ToastWindow`) that never blocks touches (`allowsHitTesting(false)`).
- Use `.done("...")` (accent/green checkmark), `.problem("...", systemImage: "...")` (red warning), and spring animations (`response: 0.4, dampingFraction: 0.85`).

### Grouped Settings Rows (`SettingsView.swift` Pattern)
- Organize Settings into `SettingsSectionHeader` + grouped `VStack(spacing: 0)` rows with `.settingsSectionRows()` rounded container styling, colored `28×28` icon badges, optional trailing status text (`SubtitleText`), and inline `ToggleRow` controls.

### Progressive iOS Surface Modifiers (`ViewExtension.swift` Pattern)
- Isolate OS-gated modifiers (e.g., `#available(iOS 26.0, *)` `.glassEffect(...)` / `.safeAreaBar(...)` vs. iOS 17–18 `safeAreaInset` + gradient/material fallbacks) in a single `ViewExtension.swift` file so feature views stay clean and declarative.

---

## 4. Swift & Architecture Guidelines

1. **Shared App Group Single Source of Truth:**
   - All shared `UserDefaults` keys and the persistent store file MUST reside inside the App Group container (`group.<bundle-id>.daymark`).
   - Both the main app target and the `DaymarkWidgets` extension read and write through the same `DaymarkCore` / `Shared` repository layer.
2. **Pure Domain Engines (Value Types, Zero UI/DB Coupling):**
   - Date keys (`LocalDateKey`), schedule evaluation (`ScheduleEngine`), streak & consistency computation (`StreakEngine`), and insights aggregation (`AnalyticsEngine`) must be pure `Sendable` Swift structs/functions that take `(habits, schedules, logs, referenceDate)` and return deterministic outputs.
   - This makes every edge case (DST, unscheduled weekends, midnight rollover, retroactive edits) unit-testable in milliseconds without launching UI or CoreData/SQLite.
3. **Redraw & Performance Discipline (`InsightsView.swift` Pattern):**
   - Key expensive dashboard/chart computations behind an `Equatable` `DashboardKey` and `.task(id: dashboardKey)` with short cancellation-friendly debouncing when burst saves occur.
   - Keep `View` bodies shallow; extract subviews (`HabitRowView`, `DailyProgressCard`, `NumericStepperSheet`) with explicit value inputs and `.equatable()` where helpful.
4. **Immediate Widget Feedback & Timeline Hygiene (`QuickAddWidget.swift` Pattern):**
   - Record transient widget tap feedback in App Group `UserDefaults` (`QuickCheckInFeedback`) *before* triggering `WidgetCenter.shared.reloadAllTimelines()`, and include a follow-up timeline entry to clear the highlight and a `00:00:01` midnight rollover entry so daily percentages reset automatically at midnight.
5. **Haptics & Accessibility:**
   - Wrap haptic triggers in a central `HapticsManager` respecting the user's `haptics` setting (`None`, `Subtle`, `Crisp`) and `UIAccessibility.isReduceMotionEnabled`.
   - Provide explicit `.accessibilityLabel`, `.accessibilityValue`, and `.accessibilityAction` on custom controls (`+` button, progress rings, habit rows).
6. **Mandatory Unit Test Categories (`daymarkTests`):**
   - `LocalDateKeyTests` (calendar math, DST transitions, year boundaries)
   - `ScheduleEngineTests` (daily, specific weekdays, every-N-days interval, weekly quota)
   - `StreakEngineTests` (unscheduled days skipped, incomplete today preserves streak, missed yesterday resets streak, retroactive history edit)
   - `BackupRoundTripTests` (JSON export → wipe → import preserves IDs, schedules, logs, and settings)
   - `DataIntegrityTests` (unique `(habitId, logDate)` enforcement, orphan prevention, migration safety)
