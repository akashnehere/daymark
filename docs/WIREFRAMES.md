# DAYMARK — Structural Wireframes

Low-fidelity structural blueprints combining **ChatGPT's DAYMARK screen layout** with **floating tab bar, top toast band, continuous-corner cards, and grouped settings**.

> All interactive rows maintain a minimum `44pt` hit target. All cards use `RoundedRectangle(cornerRadius: R, style: .continuous)`.

---

## 1. Today Screen (`TodayView`)

```text
+------------------------------------------+
|  [Status Bar / Dynamic Island Safe Area] |
|  (Optional Floating ToastCapsule Band)   |
+------------------------------------------+
|  WEDNESDAY, 9 DECEMBER        [Manage]   |  <- SubtitleText (12pt semibold) + circular icon button (36x36)
|  Today.                                  |  <- Large Title (34pt bold SF Pro Rounded)
+------------------------------------------+
|  +------------------------------------+  |
|  |  DAILY PROGRESS        [60% Ring]  |  |  <- SecondaryBackground (#24272D) + 1pt Outline (#2E313A)
|  |  3/5 completed             60%     |  |     Corner radius: 16pt continuous
|  |  Good progress. 2 left today.      |  |     RingView: 56x56, lineWidth 6pt, AccentLime (#C4F36B)
|  +------------------------------------+  |
|                                          |
|  YOUR HABITS · 3 OF 5                    |  <- Section Kicker (12pt semibold SubtitleText)
|                                          |
|  +------------------------------------+  |
|  | [Icon] Morning workout       ( v ) |  |  <- 30x30 tinted squircle (radius 10) | AccentLime check
|  |        Fitness · 45 min · 12d      |  |     Height >= 60pt, 14pt continuous card
|  +------------------------------------+  |
|  +------------------------------------+  |
|  | [Icon] Read a book           ( v ) |  |
|  |        Learning · 20 min · 8d      |  |
|  +------------------------------------+  |
|  +------------------------------------+  |
|  | [Icon] Japanese practice     ( v ) |  |
|  |        Learning · 15 min · 5d      |  |
|  +------------------------------------+  |
|  +------------------------------------+  |
|  | [Icon] Drink 3L water     [1.5/3L] |  |  <- Numeric habit: pill badge + subtle bottom progress bar
|  |        Health · 3 litres · 3d      |  |     Tap opens NumericStepperSheet
|  +------------------------------------+  |
|  +------------------------------------+  |
|  | [Icon] Evening walk          (   ) |  |  <- Unchecked ring (1.5pt Outline)
|  |        Fitness · 30 min · 6d       |  |     Tap toggles complete immediately
|  +------------------------------------+  |
|                                          |
|~~~~~~ LinearGradient Scrim Fade ~~~~~~~~~|  <- Fades scroll content into PrimaryBackground (#000000)
|  [Today]  [Insights]  ( + )  [Hist] [Set]|  <- native iOS patterns CustomTabBar + 65x38 glass + capsule
+------------------------------------------+
|         [Home Indicator Safe Area]       |
+------------------------------------------+
```

---

## 2. Numeric Stepper Sheet & Habit Editor Sheet

### 2A. `NumericStepperSheet` (Detent: ~340pt)
```text
+------------------------------------------+
|                 [Grabber]                |
|  [Icon] Drink 3L water          [Close]  |
|         Health · Target: 3.0 litres      |
+------------------------------------------+
|                                          |
|             1.5 / 3.0 litres             |  <- Large SF Pro Rounded .monospacedDigit()
|       [=========>             ] 50%      |  <- Progress bar (AccentLime)
|                                          |
|     [ +0.25 ]   [ +0.5 ]    [ +1.0 ]     |  <- Quick-increment pills (44pt height)
|                                          |
|  [ Reset ]          [  Mark Complete  ]  |  <- Secondary + AccentLime primary CTA
+------------------------------------------+
```

### 2B. `HabitEditorSheet` (Create / Edit)
```text
+------------------------------------------+
|  [X]          New Habit          [Save]  |  <- Top toolbar (Cancel + AccentLime Save pill)
+------------------------------------------+
|  NAME & ICON                             |
|  +------------------------------------+  |
|  | [Color/Symbol Badge]  Habit Name   |  |  <- Auto-picks nextHabitColour(used:)
|  +------------------------------------+  |
|                                          |
|  TRACKING TYPE                           |
|  [ Checkbox ]  [ Numeric ]  [ Duration ] |  <- Segmented continuous pill
|  +------------------------------------+  |
|  | Target: [ 3 ]   Unit: [ litres   ] |  |  <- Shown for Numeric / Duration
|  +------------------------------------+  |
|                                          |
|  SCHEDULE                                |
|  [ Daily ] [ Weekdays ] [ Interval ]     |
|  ( M ) ( T ) ( W ) ( T ) ( F ) ( S ) ( S)|  <- 38x38 weekday chips (AccentLime when active)
|                                          |
|  REMINDER                                |
|  +------------------------------------+  |
|  | Daily Reminder            [Toggle] |  |
|  | Time                      [ 07:00 ]|  |
|  +------------------------------------+  |
|                                          |
|  [ Archive / Delete Habit ]              |  <- Shown in Edit mode only (AlertRed)
+------------------------------------------+
```

---

## 3. Insights Screen (`InsightsView`)

```text
+------------------------------------------+
|  Insights.              [ 7D | 30D | All]|  <- Title + segmented period pill
+------------------------------------------+
|  +-----------------+ +-----------------+ |
|  | [Icon] 7D RATE  | | [Icon] STREAK   | |  <- native iOS patterns InsightsSummaryBlockView (12pt radius)
|  |        82%      | |        12 days  | |     TertiaryBackground (#16181D) + Outline
|  +-----------------+ +-----------------+ |
|                                          |
|  CONSISTENCY HEATMAP                     |
|  +------------------------------------+  |
|  |  Oct        Nov        Dec         |  |
|  |  [] [] [] [] [] [] [] [] [] [] []  |  |  <- 4-step AccentLime opacity squares
|  |  [] [] [] [] [] [] [] [] [] [] []  |  |     (Empty = TertiaryBackground)
|  +------------------------------------+  |
|                                          |
|  DAILY COMPLETION TREND                  |
|  +------------------------------------+  |
|  | 100% |      /\        /\           |  |  <- Swift Charts area/line in AccentLime
|  |  50% |   /\/  \  /\  /  \          |  |
|  |   0% +---------------------------- |  |
|  +------------------------------------+  |
|                                          |
|  HABIT PERFORMANCE                       |
|  +------------------------------------+  |
|  | [Icon] Morning workout   94% | 12d |  |  <- Ordered by consistency %
|  | [Icon] Read a book       86% |  8d |  |
|  | [Icon] Drink 3L water    71% |  3d |  |
|  +------------------------------------+  |
|                                          |
|  [Today]  [Insights]  ( + )  [Hist] [Set]|
+------------------------------------------+
```

---

## 4. History Screen (`HistoryView`)

```text
+------------------------------------------+
|  History.                      [Habits]  |  <- Header + button to open HabitsCatalogView
+------------------------------------------+
|  <   December 2026                   >   |  <- Month navigation
|  M   T   W   T   F   S   S               |
|      1   2   3   4   5   6               |  <- Completion dot / ring under each date
|      o   o   o   *   o   .               |
|  7   8  [9] 10  11  12  13               |  <- Selected day highlighted in AccentLime
|  o   o   *                               |
+------------------------------------------+
|  WEDNESDAY, 9 DECEMBER · 3/5 (60%)       |
|  +------------------------------------+  |
|  | [Icon] Morning workout       ( v ) |  |  <- Tap toggles or opens stepper to correct past day
|  +------------------------------------+  |
|  +------------------------------------+  |
|  | [Icon] Drink 3L water     [1.5/3L] |  |
|  +------------------------------------+  |
|  +------------------------------------+  |
|  | [Icon] Evening walk          (   ) |  |
|  +------------------------------------+  |
|                                          |
|  [Today]  [Insights]  ( + )  [Hist] [Set]|
+------------------------------------------+
```

---

## 5. Settings Screen (`SettingsView` — Grouped Settings Style)

```text
+------------------------------------------+
|  Settings.                               |
+------------------------------------------+
|  GENERAL                                 |
|  +------------------------------------+  |
|  | [Icon] Manage Habits            >  |  |  <- 28x28 colored squircle icon + title + trailing value
|  | [Icon] Week Starts On   Monday  >  |  |
|  | [Icon] Haptics          Subtle  >  |  |
|  | [Icon] Authentication      Off  >  |  |
|  +------------------------------------+  |
|                                          |
|  APPEARANCE & WIDGETS                    |
|  +------------------------------------+  |
|  | [Icon] Theme         OLED Dark  >  |  |
|  | [Icon] Font      SF Pro Rounded >  |  |
|  | [Icon] Widget Layout            >  |  |
|  | [Icon] Lock Screen Privacy [Off]   |  |  <- Inline ToggleRow
|  +------------------------------------+  |
|                                          |
|  NOTIFICATIONS & DATA                    |
|  +------------------------------------+  |
|  | [Icon] Reminders       Enabled  >  |  |
|  | [Icon] Export Backup (JSON)     >  |  |
|  | [Icon] Restore Backup           >  |  |
|  | [Icon] Erase All Data           >  |  |
|  +------------------------------------+  |
|                                          |
|  [Today]  [Insights]  ( + )  [Hist] [Set]|
+------------------------------------------+
```

---

## 6. WidgetKit & Control Center Structural Wireframes

### 6A. Lock Screen (`accessoryCircular` & `accessoryRectangular`)
```text
Circular (accessoryCircular)        Rectangular (accessoryRectangular)
+---------------+                   +----------------------------------+
|    ( 60% )    |                   | TODAY'S HABITS                   |
|     3 / 5     |                   | • Water (1.5/3L)                 |
+---------------+                   | • Evening walk · 30m             |
                                    | +0 more                          |
                                    +----------------------------------+
```

### 6B. Home Screen Medium (`systemMedium`)
```text
+--------------------------------------------------+
|  TODAY · WED 9 DEC                       [ 60% ] |
|  [v] Morning workout      [v] Read a book        |  <- Interactive AppIntent toggle buttons
|  [v] Japanese practice    [ ] Evening walk       |     (2x2 grid or 4 compact rows)
+--------------------------------------------------+
```

### 6C. Home Screen Large (`systemLarge`)
```text
+--------------------------------------------------+
|  Your week.                         [ 82% WEEK ] |
|  M   T   W   T   F   S   S           12d streak  |
|  *   *   *   *   o   .   .                       |
|--------------------------------------------------|
|  TODAY · 3 OF 5                                  |
|  [v] Morning workout                    45 min   |  <- Interactive ToggleHabitIntent rows
|  [v] Read a book                        20 min   |
|  [v] Japanese practice                  15 min   |
|  [ ] Drink 3L water                   1.5 / 3L   |
|  [ ] Evening walk                       30 min   |
+--------------------------------------------------+
```
