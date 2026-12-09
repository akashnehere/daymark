import DaymarkCore
import SwiftUI

enum CreateEntryKind: String, CaseIterable, Identifiable {
    case habit = "Habit"
    case goal = "Goal"

    var id: String { rawValue }
}

struct GoalEditorSheet: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let goalToEdit: Goal?
    var createKind: Binding<CreateEntryKind>?

    @State private var name: String = ""
    @State private var symbolName: String = "flag.fill"
    @State private var colorHex: String = HabitPalette.colors[0]
    @State private var startDate: Date = Calendar.current.startOfDay(for: .now)
    @State private var endDate: Date = Calendar.current.date(byAdding: .day, value: 30, to: Calendar.current.startOfDay(for: .now)) ?? .now
    @State private var progressMode: GoalProgressMode = .timeline
    @State private var targetValueText: String = "10"
    @State private var currentValueText: String = "0"
    @State private var unit: String = ""
    @State private var reminderEnabled: Bool = true
    @State private var reminderTime: Date = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: .now) ?? .now
    @State private var hasLoaded = false
    @State private var isSaving = false

    private let symbolOptions: [String] = [
        "flag.fill", "target", "trophy.fill", "figure.run",
        "pills.fill", "cross.case.fill", "drop.fill", "book.fill",
        "dumbbell.fill", "leaf.fill", "flame.fill", "sparkles"
    ]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if let createKind {
                        Picker("Type", selection: createKind) {
                            ForEach(CreateEntryKind.allCases) { kind in
                                Text(kind.rawValue).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    nameAndIconSection
                    colorPaletteSection
                    timelineSection
                    progressModeSection
                    reminderSection

                    if let existing = goalToEdit {
                        Button {
                            let nextStatus: GoalStatus = existing.status == .completed ? .active : .completed
                            store.setGoalStatus(id: existing.id, status: nextStatus)
                            dismiss()
                        } label: {
                            Text(existing.status == .completed ? "Reopen Goal" : "Mark Goal Complete")
                                .font(.app(.subheadline, weight: .bold))
                                .foregroundColor(Color.AccentLimeText)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(
                                    Color.AccentLime.opacity(0.16),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)

                        Button(role: .destructive) {
                            store.deleteGoal(id: existing.id)
                            dismiss()
                        } label: {
                            Text("Delete Goal")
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
            .navigationTitle(goalToEdit == nil ? "New Goal" : "Edit Goal")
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
            Text("GOAL")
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

                    TextField("e.g., 30-Day Exercise Challenge", text: $name)
                        .font(.app(.body, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(symbolOptions, id: \.self) { symbol in
                            let selected = symbolName == symbol
                            Button {
                                HapticsManager.impact(.light)
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                    symbolName = symbol
                                }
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
                            .accessibilityAddTraits(selected ? .isSelected : [])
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
        }
    }

    private var timelineSection: some View {
        let startKey = LocalDateKey(date: startDate)
        let endKey = LocalDateKey(date: endDate)
        let totalDays = max(0, LocalDateKey.daysBetween(startKey, endKey))

        return VStack(alignment: .leading, spacing: 8) {
            Text("TIMELINE")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            VStack(spacing: 12) {
                DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                    .font(.app(.subheadline, weight: .medium))
                    .onChange(of: startDate) { _, newStart in
                        if endDate < newStart {
                            endDate = newStart
                        }
                    }

                Divider().background(Color.Outline)

                DatePicker("End Date", selection: $endDate, in: startDate..., displayedComponents: .date)
                    .font(.app(.subheadline, weight: .medium))

                Text(totalDays == 0 ? "Same-day milestone · \(endKey.startOfDay().formatted(date: .abbreviated, time: .omitted))" : "\(totalDays)-day goal · Ends \(endKey.startOfDay().formatted(date: .abbreviated, time: .omitted))")
                    .font(.app(.caption, weight: .medium))
                    .monospacedDigit()
                    .foregroundColor(Color.AccentLimeText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private var progressModeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PROGRESS BAR")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            VStack(spacing: 12) {
                Picker("Progress Mode", selection: $progressMode) {
                    Text("By Dates").tag(GoalProgressMode.timeline)
                    Text("By Target").tag(GoalProgressMode.target)
                }
                .pickerStyle(.segmented)

                if progressMode == .timeline {
                    Text("Progress bar fills automatically from your Start Date to End Date.")
                        .font(.app(.caption))
                        .foregroundColor(Color.SubtitleText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("CURRENT")
                                .font(.app(.caption2, weight: .bold))
                                .foregroundColor(Color.EvenLighterText)
                            TextField("0", text: $currentValueText)
                                .keyboardType(.decimalPad)
                                .font(.app(.body, weight: .semibold))
                                .padding(10)
                                .background(Color.SecondaryBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("TARGET")
                                .font(.app(.caption2, weight: .bold))
                                .foregroundColor(Color.EvenLighterText)
                            TextField("10", text: $targetValueText)
                                .keyboardType(.decimalPad)
                                .font(.app(.body, weight: .semibold))
                                .padding(10)
                                .background(Color.SecondaryBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("UNIT")
                                .font(.app(.caption2, weight: .bold))
                                .foregroundColor(Color.EvenLighterText)
                            TextField("sessions", text: $unit)
                                .font(.app(.body, weight: .semibold))
                                .padding(10)
                                .background(Color.SecondaryBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DAILY REMINDER")
                .font(.app(.caption2, weight: .bold))
                .foregroundColor(Color.SubtitleText)

            VStack(spacing: 10) {
                Toggle("Remind Daily About Goal", isOn: $reminderEnabled)
                    .tint(Color.AccentLime)
                    .font(.app(.subheadline, weight: .medium))

                if reminderEnabled {
                    Divider().background(Color.Outline)

                    DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                        .font(.app(.subheadline))

                    Text("Sends a daily reminder with days remaining until the end date.")
                        .font(.app(.caption))
                        .foregroundColor(Color.SubtitleText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private func loadInitialState() {
        guard !hasLoaded else { return }
        hasLoaded = true
        if let goal = goalToEdit {
            name = goal.name
            symbolName = goal.symbolName
            colorHex = goal.colorHex
            startDate = goal.startDate.startOfDay()
            endDate = goal.endDate.startOfDay()
            progressMode = goal.progressMode
            targetValueText = NumericStepperSheet.formatNumber(goal.targetValue)
            currentValueText = NumericStepperSheet.formatNumber(goal.currentValue)
            unit = goal.unit
            reminderEnabled = goal.reminderEnabled
            if let timeStr = goal.reminderTime, let hm = ReminderTriggerPlanner.parseHourMinute(timeStr) {
                reminderTime = Calendar.current.date(bySettingHour: hm.hour, minute: hm.minute, second: 0, of: .now) ?? .now
            }
        } else {
            let used = store.snapshot.goals.map(\.colorHex) + store.snapshot.habits.map(\.colorHex)
            colorHex = HabitPalette.nextHabitColour(used: used)
        }
    }

    private func save() {
        guard !isSaving else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            Toasts.shared.showProblem("Enter a goal name")
            return
        }
        isSaving = true
        defer { isSaving = false }

        let startKey = LocalDateKey(date: startDate)
        let endKey = max(startKey, LocalDateKey(date: endDate))
        let parsedTarget = Double(targetValueText.replacingOccurrences(of: ",", with: ".")) ?? 10
        let finalTarget = progressMode == .target ? max(0.1, parsedTarget) : 100
        let parsedCurrent = Double(currentValueText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let finalCurrent = progressMode == .target ? max(0, parsedCurrent) : 0

        let resolvedStatus: GoalStatus = {
            if let existing = goalToEdit {
                if progressMode == .target && finalCurrent >= finalTarget {
                    return .completed
                }
                return existing.status
            }
            return (progressMode == .target && finalCurrent >= finalTarget) ? .completed : .active
        }()

        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let hhmm = String(format: "%02d:%02d", comps.hour ?? 9, comps.minute ?? 0)

        let goal = Goal(
            id: goalToEdit?.id ?? UUID(),
            name: trimmed,
            symbolName: symbolName,
            colorHex: colorHex,
            startDate: startKey,
            endDate: endKey,
            progressMode: progressMode,
            targetValue: finalTarget,
            currentValue: finalCurrent,
            unit: unit.trimmingCharacters(in: .whitespacesAndNewlines),
            status: resolvedStatus,
            reminderEnabled: reminderEnabled,
            reminderTime: reminderEnabled ? hhmm : nil,
            notificationIds: goalToEdit?.notificationIds ?? [],
            sortOrder: goalToEdit?.sortOrder ?? store.snapshot.goals.count,
            createdAt: goalToEdit?.createdAt ?? .now,
            updatedAt: .now
        )

        store.saveGoal(goal)
        resignKeyboard()
        dismiss()
    }

    private func resignKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

struct GoalProgressSheet: View {
    let goal: Goal
    let today: LocalDateKey
    let onUpdate: (Double, GoalStatus?) -> Void
    let onEdit: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentValue: Double

    init(
        goal: Goal,
        today: LocalDateKey,
        onUpdate: @escaping (Double, GoalStatus?) -> Void,
        onEdit: @escaping () -> Void
    ) {
        self.goal = goal
        self.today = today
        self.onUpdate = onUpdate
        self.onEdit = onEdit
        _currentValue = State(initialValue: goal.currentValue)
    }

    private var ratio: Double {
        guard goal.targetValue > 0 else { return 0 }
        return min(1.0, max(0, currentValue / goal.targetValue))
    }

    private var increments: [Double] {
        goal.targetValue <= 10 ? [1, 2] : [1, 5, 10]
    }

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: goal.symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(hex: goal.colorHex))
                    .frame(width: 36, height: 36)
                    .background(
                        Color(hex: goal.colorHex).opacity(0.20),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.name)
                        .font(.app(.headline, weight: .bold))
                        .foregroundColor(Color.PrimaryText)
                    let daysLeft = goal.daysRemaining(from: today)
                    Text(daysLeft > 0 ? "\(daysLeft) days left · Ends \(goal.endDate.startOfDay().formatted(date: .abbreviated, time: .omitted))" : "Ends \(goal.endDate.startOfDay().formatted(date: .abbreviated, time: .omitted))")
                        .font(.app(.caption, weight: .medium))
                        .foregroundColor(Color.SubtitleText)
                }

                Spacer()

                Button("Edit") {
                    dismiss()
                    onEdit()
                }
                .font(.app(.subheadline, weight: .semibold))
                .foregroundColor(Color.AccentLimeText)
            }

            VStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(NumericStepperSheet.formatNumber(currentValue))
                        .font(.app(size: 40, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(Color.PrimaryText)
                        .contentTransition(.numericText(value: currentValue))

                    Text("/ \(NumericStepperSheet.formatNumber(goal.targetValue))\(goal.unit.isEmpty ? "" : " \(goal.unit)")")
                        .font(.app(.title3, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(Color.SubtitleText)
                }

                LinearProgressBar(percent: ratio, height: 10, trackColor: Color.SecondaryBackground)

                Text("\(Int((ratio * 100).rounded()))% achieved")
                    .font(.app(.caption, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(Color.AccentLimeText)
            }
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84), value: currentValue)

            HStack(spacing: 10) {
                ForEach(increments, id: \.self) { delta in
                    Button {
                        HapticsManager.impact(.light)
                        let next = ((currentValue + delta) * 100).rounded() / 100
                        if reduceMotion {
                            currentValue = next
                        } else {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                currentValue = next
                            }
                        }
                    } label: {
                        Text("+\(NumericStepperSheet.formatNumber(delta))\(goal.unit.isEmpty ? "" : " \(goal.unit)")")
                            .font(.app(.subheadline, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(Color.PrimaryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color.SecondaryBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Color.Outline, lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                Button {
                    HapticsManager.impact(.light)
                    onUpdate(0, .active)
                    dismiss()
                } label: {
                    Text("Reset")
                        .font(.app(.subheadline, weight: .semibold))
                        .foregroundColor(Color.SubtitleText)
                        .frame(width: 92, height: 48)
                        .background(Color.SecondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    HapticsManager.notify(.success)
                    let isComplete = currentValue >= goal.targetValue
                    onUpdate(isComplete ? currentValue : goal.targetValue, .completed)
                    dismiss()
                } label: {
                    Text(currentValue >= goal.targetValue ? "Save Progress" : "Mark Complete")
                        .font(.app(.subheadline, weight: .bold))
                        .foregroundColor(Color.AccentLimeInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Color.AccentLime, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(Color.TertiaryBackground.ignoresSafeArea())
        .onDisappear {
            if currentValue != goal.currentValue {
                onUpdate(currentValue, currentValue >= goal.targetValue ? .completed : .active)
            }
        }
    }
}
