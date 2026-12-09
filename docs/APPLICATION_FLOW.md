# DAYMARK — Application Flow

How the user enters DAYMARK, navigates across the 4 primary tabs + central `+` capsule, interacts with sheets/widgets, and manages local data.

---

## 1. App Entry & Navigation Graph

```mermaid
flowchart TD
    Launch["App Launch / Deep Link / ControlWidget"] --> LockCheck{"App Lock Enabled & Grace Expired?"}
    LockCheck -- Yes --> Biometric["Face ID / Touch ID Gate (AppLockView)"]
    Biometric -- Unlocked --> TabShell
    LockCheck -- No --> TabShell["Main Shell (CustomTabBar + ToastWindow)"]

    TabShell --> Today["Tab 1: TodayView"]
    TabShell --> Insights["Tab 2: InsightsView"]
    TabShell --> History["Tab 3: HistoryView"]
    TabShell --> Settings["Tab 4: SettingsView"]
    TabShell --> PlusTap["Center + Capsule Tap"]
    TabShell --> PlusHold["Center + Capsule Long Press (0.35s)"]

    PlusTap --> NewHabit["HabitEditorSheet (New Habit)"]
    PlusHold --> AddPopover["Glass Popover Menu"]
    AddPopover --> NewHabit
    AddPopover --> QuickLog["QuickLogPickerSheet"]

    Today -- "Tap checkbox habit" --> ToggleDone["Immediate Toggle + Haptic + Widget Reload"]
    Today -- "Tap numeric/duration habit" --> StepperSheet["NumericStepperSheet (+1/+5/+15/Keypad)"]
    Today -- "Swipe or Long Press Row" --> RowActions["Edit Habit / Skip Today / Pause"]
    Today -- "Top-right Habits Button" --> Catalog["HabitsCatalogView"]
    RowActions --> EditHabit["HabitEditorSheet (Edit)"]

    Insights -- "Select 7D / 30D / 90D / All" --> InsightsUpdate["Recompute Summary, Heatmap & Trend"]
    Insights -- "Tap Habit Breakdown Row" --> HabitDetail["HabitDetailSheet (Streak & History)"]

    History -- "Select Calendar Date" --> DayLogs["Day Log List for Selected Date"]
    DayLogs -- "Tap Checkbox / Numeric Row" --> EditPastLog["Update Historical Log + Recompute Streaks"]
    History -- "Manage Habits Button" --> Catalog

    Catalog -- "Tap Habit" --> EditHabit
    Catalog -- "Tap +" --> NewHabit

    Settings --> SubTheme["Theme & OLED Mode"]
    Settings --> SubFont["Font (SF Pro Rounded / SF Pro)"]
    Settings --> SubHaptics["Haptics (None / Subtle / Crisp)"]
    Settings --> SubLock["Authentication (Face ID + Grace Period)"]
    Settings --> SubNotif["Notifications & Permission Status"]
    Settings --> SubWidgets["Widget Pinning & Lock Screen Privacy"]
    Settings --> SubBackup["Backup & Restore (JSON Export/Import)"]
    Settings --> SubErase["Erase All Data (Double Confirm)"]
```

---

## 2. Widget & OS Entry Points Flow

```mermaid
flowchart LR
    LockCirc["Lock Screen Circular Widget"] -- "Tap" --> DeepToday["Open daymark://today"]
    LockRect["Lock Screen Rectangular Widget"] -- "Tap" --> DeepToday
    CtrlCenter["Control Center / Action Button (iOS 18+)"] -- "Tap" --> DeepToday

    HomeMed["Home Screen Medium Widget"] -- "Tap Checkbox Row" --> IntentToggle["ToggleHabitIntent (In-Place Update, No App Launch)"]
    HomeMed -- "Tap Numeric/Duration Row" --> DeepHabit["Open daymark://habit/<id> -> NumericStepperSheet"]
    HomeMed -- "Tap Card Header" --> DeepToday

    HomeLarge["Home Screen Large Widget"] -- "Tap Checkbox Row" --> IntentToggle
    HomeLarge -- "Tap Header / Week Strip" --> DeepToday

    Notif["Local Reminder Notification"] -- "Tap" --> DeepHabit
```

---

## 3. Habit Check-In State Transitions

```mermaid
stateDiagram-v2
    [*] --> Pending : Scheduled day starts (00:00:01)
    Pending --> Completed : Checkbox tapped / value >= target
    Pending --> Partial : Numeric/duration 0 < value < target
    Partial --> Completed : Value reaches or exceeds target
    Partial --> Pending : Reset to 0
    Pending --> Skipped : Swipe "Skip Today"
    Partial --> Skipped : Swipe "Skip Today"
    Completed --> Pending : Checkbox untoggled / value reset
    Skipped --> Pending : Undo skip
```
