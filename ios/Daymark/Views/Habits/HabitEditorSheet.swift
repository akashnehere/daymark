import DaymarkCore
import SwiftUI

struct HabitEditorSheet: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let habitToEdit: Habit?

    @State private var name: String = ""
    @State private var trackingType: TrackingType = .checkbox
    @State private var targetValueText: String = "1"
    @State private var unit: String = ""
    @State private var colorHex: String = HabitPalette.colors[0]
    @State private var symbolName: String = "checkmark.circle.fill"
    @State private var scheduleType: ScheduleType = .daily
    @State private var selectedWeekdays: Set<Int> = [1, 2, 3, 4, 5]
    @State private var intervalDays: Int = 2
    @State private var weeklyTarget: Int = 3
    @State private var pinnedForWidget: Bool = true
    @State private var reminderEnabled: Bool = false
    @State private var reminderMode: ReminderMode = .fixedTime
    @State private var reminderDate: Date = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: .now) ?? .now
    @State private var intervalMinutes: Int = 45
    @State private var windowStartDate: Date = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: .now) ?? .now
    @State private var windowEndDate: Date = Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: .now) ?? .now
    @State private var hasLoaded = false
    @State private var isSaving = false

    private let intervalPresets: [Int] = [15, 30, 45, 60, 120]

    private let symbolOptions: [String] = [
        "checkmark.circle.fill", "figure.run", "book.fill", "drop.fill",
        "figure.walk", "brain.head.profile", "bed.double.fill", "dumbbell.fill",
        "leaf.fill", "sun.max.fill", "music.note", "laptopcomputer"
    ]

    private let weekdayLabels: [(Int, String)] = [
        (1, "M"), (2, "T"), (3, "W"), (4, "T"), (5, "F"), (6, "S"), (7, "S")
    ]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    nameAndIconSection
                    colorPaletteSection
                    trackingTypeSection
                    scheduleSection
                    reminderSection
                    widgetSection

                    if let existing = habitToEdit {
                        Button(role: .destructive) {
                            store.deleteHabit(id: existing.id)
                            dismiss()
                        } label: {
                            Text("Delete Habit")
                                .font(.app(.subheadline, weight: .bold))
                                .foregroundColor(Color.AlertRed)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(
                                    Color.AlertRed.opacity(0.14),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(18)
            }
            .background(Color.PrimaryBackground.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(habitToEdit == nil ? "New Habit" : "Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        resignKeyboard()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.bold)
                        .foregroundColor(Color.AccentLimeText)
                }
            }
        }
        .onAppear(perform: loadInitialState)
    }

    private var nameAndIconSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("HABIT")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: symbolName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Color(hex: colorHex))
                        .frame(width: 40, height: 40)
                        .background(
                            Color(hex: colorHex).opacity(0.20),
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                        )

                    TextField("e.g., Morning workout", text: $name)
                        .font(.app(.body, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(symbolOptions, id: \.self) { symbol in
                            let selected = symbolName == symbol
                            Button {
                                symbolName = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(selected ? Color(hex: colorHex) : Color.SubtitleText)
                                    .frame(width: 36, height: 36)
                                    .background(
                                        selected ? Color(hex: colorHex).opacity(0.20) : Color.SecondaryBackground,
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private var colorPaletteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("COLOUR")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(HabitPalette.colors, id: \.self) { hex in
                        let selected = colorHex.uppercased() == hex.uppercased()
                        Button {
                            colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay {
                                    if selected {
                                        Circle()
                                            .stroke(Color.PrimaryText, lineWidth: 2.5)
                                            .padding(-3)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
            }
            .padding(10)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private var trackingTypeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TRACKING TYPE")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            VStack(spacing: 12) {
                Picker("Tracking Type", selection: $trackingType) {
                    Text("Checkbox").tag(TrackingType.checkbox)
                    Text("Numeric").tag(TrackingType.numeric)
                    Text("Duration").tag(TrackingType.duration)
                }
                .pickerStyle(.segmented)

                if trackingType != .checkbox {
                    HStack {
                        Text("Daily Target")
                            .font(.app(.subheadline))
                            .foregroundColor(Color.SubtitleText)
                        Spacer()
                        TextField("Target", text: $targetValueText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.app(.body, weight: .bold))
                            .monospacedDigit()
                            .frame(width: 80)
                    }

                    Divider().background(Color.Outline)

                    HStack {
                        Text("Unit")
                            .font(.app(.subheadline))
                            .foregroundColor(Color.SubtitleText)
                        Spacer()
                        TextField(trackingType == .duration ? "min" : "litres", text: $unit)
                            .multilineTextAlignment(.trailing)
                            .font(.app(.body, weight: .semibold))
                            .frame(width: 120)
                    }
                } else {
                    HStack {
                        Text("Note / Label (optional)")
                            .font(.app(.subheadline))
                            .foregroundColor(Color.SubtitleText)
                        Spacer()
                        TextField("e.g., 20 pages", text: $unit)
                            .multilineTextAlignment(.trailing)
                            .font(.app(.subheadline))
                            .frame(width: 130)
                    }
                }
            }
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SCHEDULE")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            VStack(spacing: 12) {
                Picker("Schedule", selection: $scheduleType) {
                    Text("Daily").tag(ScheduleType.daily)
                    Text("Weekdays").tag(ScheduleType.weekdays)
                    Text("Interval").tag(ScheduleType.interval)
                    Text("Weekly").tag(ScheduleType.weeklyQuota)
                }
                .pickerStyle(.segmented)

                if scheduleType == .weekdays {
                    HStack(spacing: 6) {
                        ForEach(weekdayLabels, id: \.0) { day, label in
                            let active = selectedWeekdays.contains(day)
                            Button {
                                if active && selectedWeekdays.count > 1 {
                                    selectedWeekdays.remove(day)
                                } else {
                                    selectedWeekdays.insert(day)
                                }
                            } label: {
                                Text(label)
                                    .font(.app(.caption, weight: .bold))
                                    .foregroundColor(active ? Color.AccentLimeInk : Color.SubtitleText)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(
                                        active ? Color.AccentLime : Color.SecondaryBackground,
                                        in: Circle()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else if scheduleType == .interval {
                    Stepper("Every \(intervalDays) days", value: $intervalDays, in: 2...30)
                        .font(.app(.subheadline, weight: .medium))
                } else if scheduleType == .weeklyQuota {
                    Stepper("\(weeklyTarget) times per week", value: $weeklyTarget, in: 1...7)
                        .font(.app(.subheadline, weight: .medium))
                }
            }
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("REMINDER")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            VStack(spacing: 10) {
                Toggle("Enable Reminder", isOn: $reminderEnabled)
                    .tint(Color.AccentLime)
                    .font(.app(.subheadline, weight: .medium))

                if reminderEnabled {
                    Divider().background(Color.Outline)

                    Picker("Mode", selection: $reminderMode) {
                        Text("Fixed Time").tag(ReminderMode.fixedTime)
                        Text("Repeating").tag(ReminderMode.interval)
                    }
                    .pickerStyle(.segmented)

                    if reminderMode == .fixedTime {
                        DatePicker("Time", selection: $reminderDate, displayedComponents: .hourAndMinute)
                            .font(.app(.subheadline))
                    } else {
                        HStack(spacing: 6) {
                            ForEach(intervalPresets, id: \.self) { preset in
                                let selected = intervalMinutes == preset
                                Button {
                                    HapticsManager.impact(.light)
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                        intervalMinutes = preset
                                    }
                                } label: {
                                    Text(ReminderTriggerPlanner.formatInterval(minutes: preset))
                                        .font(.app(.caption, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundColor(selected ? Color.AccentLimeInk : Color.SubtitleText)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 32)
                                        .background(
                                            selected ? Color.AccentLime : Color.SecondaryBackground,
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Stepper(
                            "Every \(ReminderTriggerPlanner.formatInterval(minutes: intervalMinutes))",
                            value: $intervalMinutes,
                            in: 5...480,
                            step: 5
                        )
                        .font(.app(.subheadline, weight: .medium))

                        DatePicker("From", selection: $windowStartDate, displayedComponents: .hourAndMinute)
                            .font(.app(.subheadline))
                        DatePicker("Until", selection: $windowEndDate, displayedComponents: .hourAndMinute)
                            .font(.app(.subheadline))

                        intervalSummaryFooter
                    }
                }
            }
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private var widgetSection: some View {
        Toggle("Pin to Home Screen Widgets", isOn: $pinnedForWidget)
            .tint(Color.AccentLime)
            .font(.app(.subheadline, weight: .medium))
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
    }

    private func loadInitialState() {
        guard !hasLoaded else { return }
        hasLoaded = true
        if let habit = habitToEdit {
            name = habit.name
            trackingType = habit.trackingType
            targetValueText = NumericStepperSheet.formatNumber(habit.targetValue)
            unit = habit.unit
            colorHex = habit.colorHex
            symbolName = habit.symbolName
            pinnedForWidget = habit.pinnedForWidget

            if let sched = store.snapshot.schedulesByHabit[habit.id] {
                scheduleType = sched.scheduleType
                if !sched.daysOfWeek.isEmpty {
                    selectedWeekdays = Set(sched.daysOfWeek)
                }
                intervalDays = sched.intervalDays ?? 2
                weeklyTarget = sched.weeklyTarget ?? 3
            }

            if let rem = store.snapshot.remindersByHabit[habit.id] {
                reminderEnabled = rem.enabled
                reminderMode = rem.mode
                if let timeStr = rem.reminderTime, let parsed = Self.dateFromHHmm(timeStr) {
                    reminderDate = parsed
                }
                intervalMinutes = rem.resolvedIntervalMinutes
                if let startStr = rem.windowStart, let parsedStart = Self.dateFromHHmm(startStr) {
                    windowStartDate = parsedStart
                }
                if let endStr = rem.windowEnd, let parsedEnd = Self.dateFromHHmm(endStr) {
                    windowEndDate = parsedEnd
                }
            }
        } else {
            let used = store.snapshot.habits.map(\.colorHex)
            colorHex = HabitPalette.nextHabitColour(used: used)
        }
    }

    private func save() {
        guard !isSaving else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            Toasts.shared.showProblem("Enter a habit name")
            return
        }
        isSaving = true
        defer { isSaving = false }

        let parsedTarget = Double(targetValueText.replacingOccurrences(of: ",", with: ".")) ?? 1
        let finalTarget = trackingType == .checkbox ? 1.0 : max(0.1, parsedTarget)

        let habit = Habit(
            id: habitToEdit?.id ?? UUID(),
            name: trimmed,
            categoryId: habitToEdit?.categoryId,
            trackingType: trackingType,
            targetValue: finalTarget,
            unit: unit.trimmingCharacters(in: .whitespacesAndNewlines),
            colorHex: colorHex,
            symbolName: symbolName,
            startDate: habitToEdit?.startDate ?? store.todayKey,
            status: habitToEdit?.status ?? .active,
            sortOrder: habitToEdit?.sortOrder ?? store.snapshot.habits.count,
            pinnedForWidget: pinnedForWidget,
            createdAt: habitToEdit?.createdAt ?? .now,
            updatedAt: .now
        )

        let existingSchedule = store.snapshot.schedulesByHabit[habit.id]
        let schedule = HabitSchedule(
            id: existingSchedule?.id ?? UUID(),
            habitId: habit.id,
            scheduleType: scheduleType,
            daysOfWeek: Array(selectedWeekdays).sorted(),
            intervalDays: scheduleType == .interval ? intervalDays : nil,
            weeklyTarget: scheduleType == .weeklyQuota ? weeklyTarget : nil
        )

        let reminder: Reminder?
        if reminderEnabled {
            let existingRem = store.snapshot.remindersByHabit[habit.id]
            if reminderMode == .fixedTime {
                reminder = Reminder(
                    id: existingRem?.id ?? UUID(),
                    habitId: habit.id,
                    mode: .fixedTime,
                    reminderTime: Self.hhmm(from: reminderDate),
                    enabled: true,
                    notificationIds: existingRem?.notificationIds ?? []
                )
            } else {
                let startStr = Self.hhmm(from: windowStartDate)
                let endStr = Self.hhmm(from: windowEndDate)
                let previewSlots = ReminderTriggerPlanner.intervalSlots(
                    windowStart: startStr,
                    windowEnd: endStr,
                    intervalMinutes: intervalMinutes
                )
                guard !previewSlots.isEmpty else {
                    Toasts.shared.showProblem("Set an end time after start time")
                    return
                }
                reminder = Reminder(
                    id: existingRem?.id ?? UUID(),
                    habitId: habit.id,
                    mode: .interval,
                    reminderTime: nil,
                    intervalHours: intervalMinutes % 60 == 0 ? intervalMinutes / 60 : nil,
                    intervalMinutes: intervalMinutes,
                    windowStart: startStr,
                    windowEnd: endStr,
                    enabled: true,
                    notificationIds: existingRem?.notificationIds ?? []
                )
            }
        } else {
            reminder = nil
        }

        store.saveHabit(habit, schedule: schedule, reminder: reminder)
        resignKeyboard()
        dismiss()
    }

    @ViewBuilder
    private var intervalSummaryFooter: some View {
        let startStr = Self.hhmm(from: windowStartDate)
        let endStr = Self.hhmm(from: windowEndDate)
        let slots = ReminderTriggerPlanner.intervalSlots(
            windowStart: startStr,
            windowEnd: endStr,
            intervalMinutes: intervalMinutes
        )

        if slots.isEmpty {
            Text("End time must be after start time.")
                .font(.app(.caption, weight: .medium))
                .foregroundColor(Color.AlertRed)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if slots.count > ReminderTriggerPlanner.defaultMaxPendingSlots {
            Text("\(slots.count) reminders/day exceeds iOS's \(ReminderTriggerPlanner.defaultMaxPendingSlots)-slot cap. Increase interval or shorten window.")
                .font(.app(.caption, weight: .medium))
                .foregroundColor(Color.WarningAmber)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text("\(slots.count) \(slots.count == 1 ? "reminder" : "reminders")/day · \(startStr)–\(endStr)")
                .font(.app(.caption, weight: .medium))
                .monospacedDigit()
                .foregroundColor(Color.AccentLimeText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func resignKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private static func hhmm(from date: Date) -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 8, comps.minute ?? 0)
    }

    private static func dateFromHHmm(_ raw: String) -> Date? {
        guard let hm = ReminderTriggerPlanner.parseHourMinute(raw) else { return nil }
        return Calendar.current.date(bySettingHour: hm.hour, minute: hm.minute, second: 0, of: .now)
    }
}
