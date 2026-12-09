# DAYMARK — Visual UI Mockups

Visual specification showing how **ChatGPT's OLED Black + `#C4F36B` Lime aesthetic** blends with **`dimeApp`'s restrained iOS-native simplicity** across all app screens and widgets.

---

## 1. Visual Design Language Synthesis

| Element | Dark Theme (OLED Default) | Light Theme (`dimeApp`-Inspired) |
| --- | --- | --- |
| **Root Canvas (`PrimaryBackground`)** | `#08090B` / `#000000` | `#FFFFFF` |
| **Card Surfaces (`TertiaryBackground` / `SecondaryBackground`)** | `#16181D` / `#24272D` | `#F6F6F6` / `#FFFFFF` |
| **Strokes (`Outline`)** | `#2E313A` (`1pt` continuous) | `#ECF0F4` / `#E5E7EB` (`1pt` continuous) |
| **Primary Accent (`AccentLime`)** | `#C4F36B` | `#5B8F00` / `#4D7C0F` (high-contrast moss lime on white) |
| **Text (`PrimaryText` / `SubtitleText`)** | `#FFFFFF` / `#8E8E93` | `#010101` / `#6B7280` |
| **Floating `+` Capsule (`CustomTabBar`)** | `#FFFFFF` pill with `#08090B` `+` | `#3C3C3C` pill with `#FFFFFF` `+` (`dimeApp` `DarkBackground`) |
| **Category / Habit Icons** | `32×32` continuous squircles tinted at `22%` opacity | `32×32` continuous squircles tinted at `18–22%` opacity |
| **Typography** | `SF Pro Rounded` (`Font.app`) with `.monospacedDigit()` | `SF Pro Rounded` (`Font.app`) with `.monospacedDigit()` |

---

## 2. Dark vs. Light Theme Comparison

![Dark vs Light Theme Screen Mockups](./assets/mockups/themes-dark-vs-light.svg)

![Dark vs Light Theme Widget Mockups](./assets/mockups/widgets-dark-vs-light.svg)

---

## 3. Core Screens: Today, Numeric Stepper & Insights (OLED Dark)

![Today, Numeric Stepper Sheet, and Insights Mockups](./assets/mockups/screens-core.svg)

### Visual Highlights
- **Today (`01`):** Large `Today.` header paired with a `dimeApp`-style circular top-right Manage button. The `DAILY PROGRESS` card pairs bold tabular counts (`3/5 completed`) with a `RingView` gauge in `#C4F36B`. Completed checkbox rows show a solid `#C4F36B` check circle; numeric/duration rows (`Drink 3L water`) show a tinted progress pill (`1.5/3L`) and subtle bottom bar.
- **Numeric Stepper Sheet (`02`):** Compact bottom sheet with oversized tabular readout (`1.5 / 3.0 L`), quick-increment pills (`+0.25 L`, `+0.5 L`, `+1.0 L`), and a high-contrast `#C4F36B` `Mark Complete` CTA.
- **Insights (`03`):** `Insights.` title with segmented `7D / 30D / All` pill, `dimeApp`-inspired `InsightsSummaryBlockView` cards (`CONSISTENCY 82%`, `BEST STREAK 12 days`), 4-step `#C4F36B` completion heatmap, smooth line trend, and per-habit consistency rows.

---

## 3. History, Settings & Floating Toast

![History and Settings Mockups](./assets/mockups/screens-history-settings.svg)

### Visual Highlights
- **History (`04`):** Minimal monthly calendar card with `#C4F36B` (completed) and `#F59E0B` (partial) status dots beneath each day; selecting a past day highlights it with a `#C4F36B` circle and lets the user toggle or edit that day's habits retroactively.
- **Settings (`05`):** Classic `dimeApp` grouped list cards (`26×26` colored squircle SF Symbol badges, trailing values in `#8E8E93`, inline toggles) plus the floating top `ToastCapsule` (`"Backup exported to Files"`) anchored below the Dynamic Island.

---

## 4. iPhone Lock Screen, Home Screen & Control Center Widgets

![Lock Screen, Home Screen, and Control Center Widget Mockups](./assets/mockups/widgets-ios.svg)

### Visual Highlights
- **Lock Screen (`accessoryCircular` & `accessoryRectangular`):** High-legibility monochrome ring gauge (`60%`, `3/5`) and compact next-habits card; tapping opens `daymark://today`.
- **Home Screen Medium (`systemMedium`):** `2×2` interactive `ToggleHabitIntent` tiles on `#08090B` with `#C4F36B` checkmarks and a `60%` status pill.
- **Home Screen Large (`systemLarge`):** `THIS WEEK` (`M T W T F S S`) progress dots, `82% consistency · 12d streak`, and a 5-row interactive checklist below.
- **Control Center / Lock Corner (`QuickCheckInControl`):** iOS 18+ `ControlWidget` button for instant check-in access.
