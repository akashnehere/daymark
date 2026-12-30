import DaymarkCore
import SwiftUI

private enum TodayActiveSheet: Identifiable {
    case stepper(TodayHabitItem)
    case edit(Habit)

    var id: String {
        switch self {
        case .stepper(let item): return "stepper-\(item.id)"
        case .edit(let habit): return "edit-\(habit.id.uuidString)"
        }
    }
}

struct TodayView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Binding var deepLinkedHabitId: UUID?
    var scrollToTopTrigger: Int = 0
    var onOpenCatalog: () -> Void
    var onAddHabit: () -> Void

    @State private var activeSheet: TodayActiveSheet?

    private var summary: DailyDashboardSummary {
        store.todaySummary
    }

    private var bestCurrentStreak: Int {
        summary.items.map(\.streak.currentStreak).max() ?? 0
    }

    private var formattedHeaderDate: String {
        L10n.formattedDate(store.todayKey.startOfDay(), template: "EEEEdMMMM", locale: locale).uppercased(with: locale)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ScrollTopAnchor()

                VStack(alignment: .leading, spacing: 18) {
                    headerRow

                    if store.snapshot.habits.isEmpty {
                        firstLaunchEmptyState
                    } else if summary.items.isEmpty {
                        restDayCard
                    } else {
                        dailyProgressCard
                        habitsListSection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
            }
        }
        .background(Color.PrimaryBackground.ignoresSafeArea())
        .tabBarClearance()
        .scrollToTop(trigger: scrollToTopTrigger)
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .stepper(let item):
                NumericStepperSheet(
                    habit: item.habit,
                    date: store.todayKey,
                    initialValue: item.currentValue
                ) { newValue, explicitStatus in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.40, dampingFraction: 0.84)) {
                        store.updateProgress(
                            habitId: item.habit.id,
                            on: store.todayKey,
                            value: newValue,
                            status: explicitStatus
                        )
                    }
                }
                .presentationDetents([.height(415)])
                .presentationDragIndicator(.visible)
            case .edit(let habit):
                HabitEditorSheet(habitToEdit: habit)
                    .environment(store)
            }
        }
        .onChange(of: deepLinkedHabitId, initial: true) { _, newId in
            guard let newId else { return }
            deepLinkedHabitId = nil
            store.refreshFromDisk()
            guard let item = summary.items.first(where: { $0.habit.id == newId }) else { return }
            if item.habit.trackingType == .checkbox {
                if !item.isCompleted {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82)) {
                        store.toggleCheckbox(habitId: item.habit.id, on: store.todayKey)
                    }
                }
            } else {
                activeSheet = nil
                Task { @MainActor in
                    activeSheet = .stepper(item)
                }
            }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(formattedHeaderDate)
                    .font(.app(.caption, weight: .bold))
                    .tracking(1.0)
                    .foregroundColor(Color.SubtitleText)

                Text("Today.")
                    .font(.app(.largeTitle, weight: .bold))
                    .foregroundColor(Color.PrimaryText)
            }

            Spacer()

            Button {
                HapticsManager.impact(.light)
                onOpenCatalog()
            } label: {
                Text("Habits")
                    .font(.app(.subheadline, weight: .semibold))
                    .foregroundColor(Color.PrimaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.TertiaryBackground, in: Capsule())
                    .overlay {
                        Capsule().stroke(Color.Outline, lineWidth: 1)
                    }
            }
            .buttonStyle(HabitRowButtonStyle())
            .accessibilityLabel("Manage Habits")
        }
    }

    private var dailyProgressCard: some View {
        let done = summary.completedCount
        let total = summary.scheduledCount
        let isComplete = total > 0 && done == total

        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("DAILY PROGRESS")
                        .font(.app(.caption2, weight: .bold))
                        .tracking(0.8)
                        .foregroundColor(Color.SubtitleText)

                    Text(isComplete ? "COMPLETE" : "IN PROGRESS")
                        .font(.app(size: 10, weight: .bold))
                        .foregroundColor(Color.AccentLimeText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.AccentLime.opacity(isComplete ? 0.24 : 0.16), in: Capsule())
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isComplete)
                }

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(done)/\(total)")
                        .font(.app(size: 28, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(Color.PrimaryText)
                        .contentTransition(.numericText(value: Double(done)))

                    Text("completed")
                        .font(.app(.subheadline, weight: .medium))
                        .foregroundColor(Color.SubtitleText)
                }

                Text(progressStatusCopy(done: done, total: total))
                    .font(.app(.footnote, weight: .regular))
                    .foregroundColor(Color.SubtitleText)

                if bestCurrentStreak > 0 {
                    Text("Best active streak: \(bestCurrentStreak) days")
                        .font(.app(.caption2, weight: .medium))
                        .foregroundColor(Color.EvenLighterText)
                }
            }

            Spacer(minLength: 8)

            ZStack {
                RingView(
                    percent: summary.completionRatio,
                    lineWidth: 7,
                    activeColor: Color.AccentLime,
                    trackColor: Color.SecondaryBackground
                )

                Text(L10n.formatPercent(summary.percentageInt, locale: locale))
                    .font(.app(.subheadline, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(Color.PrimaryText)
                    .contentTransition(.numericText(value: Double(summary.percentageInt)))
            }
            .frame(width: 72, height: 72)
        }
        .padding(16)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.Outline, lineWidth: 1)
        }
        .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.85), value: summary.completionRatio)
        .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.85), value: done)
    }

    private var habitsListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("YOUR HABITS · \(summary.completedCount) OF \(summary.scheduledCount)")
                .font(.app(.caption2, weight: .bold))
                .tracking(0.9)
                .foregroundColor(Color.SubtitleText)

            LazyVStack(spacing: 10) {
                ForEach(summary.items) { item in
                    TodayHabitRow(item: item) {
                        handleRowTap(item)
                    }
                    .contextMenu {
                        Button {
                            activeSheet = .edit(item.habit)
                        } label: {
                            Label("Edit Habit", systemImage: "pencil")
                        }

                        if item.log?.status == .skipped {
                            Button {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                                    store.updateProgress(habitId: item.habit.id, on: store.todayKey, value: 0, status: .pending)
                                }
                            } label: {
                                Label("Undo Skip", systemImage: "arrow.uturn.backward")
                            }
                        } else {
                            Button {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                                    store.updateProgress(habitId: item.habit.id, on: store.todayKey, value: 0, status: .skipped)
                                }
                            } label: {
                                Label("Skip Today", systemImage: "forward.fill")
                            }
                        }

                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                                store.setHabitStatus(id: item.habit.id, status: .paused)
                            }
                        } label: {
                            Label("Pause Habit", systemImage: "pause.circle")
                        }
                    }
                }
            }
        }
    }

    private var restDayCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 28))
                .foregroundColor(Color.AccentLime)
            Text("Rest day")
                .font(.app(.headline, weight: .bold))
                .foregroundColor(Color.PrimaryText)
            Text("No habits are scheduled for today.")
                .font(.app(.subheadline))
                .foregroundColor(Color.SubtitleText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.Outline, lineWidth: 1)
        }
    }

    private var firstLaunchEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 30))
                .foregroundColor(Color.AccentLime)

            Text("Build your everyday.")
                .font(.app(.title3, weight: .bold))
                .foregroundColor(Color.PrimaryText)

            Text("Create your first personal habit or load a starter routine to explore DayMark.")
                .font(.app(.subheadline))
                .foregroundColor(Color.SubtitleText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)

            HStack(spacing: 10) {
                Button {
                    onAddHabit()
                } label: {
                    Text("New Habit")
                        .font(.app(.subheadline, weight: .bold))
                        .foregroundColor(Color.AccentLimeInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color.AccentLime, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)

                #if DEBUG
                Button {
                    store.loadSampleRoutine()
                } label: {
                    Text("Load Sample")
                        .font(.app(.subheadline, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color.SecondaryBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(Color.Outline, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                #endif
            }
            .padding(.top, 6)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.Outline, lineWidth: 1)
        }
    }

    private func handleRowTap(_ item: TodayHabitItem) {
        if item.habit.trackingType == .checkbox {
            if reduceMotion {
                store.toggleCheckbox(habitId: item.habit.id, on: store.todayKey)
            } else {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    store.toggleCheckbox(habitId: item.habit.id, on: store.todayKey)
                }
            }
        } else {
            HapticsManager.impact(.light)
            activeSheet = .stepper(item)
        }
    }

    private func progressStatusCopy(done: Int, total: Int) -> String {
        if total == 0 { return String(localized: "No habits scheduled.") }
        if done == 0 { return String(localized: "Tap any habit below to begin.") }
        if done == total { return String(localized: "Every scheduled habit is complete.") }
        let remaining = total - done
        return String(localized: "\(remaining) more habits to complete today.")
    }
}

private struct TodayHabitRow: View {
    let item: TodayHabitItem
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var habitColor: Color {
        Color(hex: item.habit.colorHex)
    }

    private var isNumeric: Bool {
        item.habit.trackingType != .checkbox
    }

    private var isSkipped: Bool {
        item.log?.status == .skipped
    }

    private var subtitleText: String {
        var parts: [String] = []
        if isNumeric {
            parts.append("\(NumericStepperSheet.formatNumber(item.habit.targetValue)) \(item.habit.unit)")
        } else if !item.habit.unit.isEmpty {
            parts.append(item.habit.unit)
        }
        if item.streak.currentStreak > 0 {
            let unitSuffix = L10n.tr(item.streak.unit == .weeks ? "w" : "d")
            parts.append("\(item.streak.currentStreak)\(unitSuffix)")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: item.habit.symbolName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(habitColor)
                        .frame(width: 34, height: 34)
                        .background(
                            habitColor.opacity(0.20),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.habit.name)
                            .font(.app(.body, weight: .semibold))
                            .foregroundColor(isSkipped ? Color.SubtitleText : Color.PrimaryText)
                            .strikethrough(isSkipped)
                            .lineLimit(1)

                        if !subtitleText.isEmpty {
                            Text(subtitleText)
                                .font(.app(.caption, weight: .medium))
                                .monospacedDigit()
                                .foregroundColor(Color.SubtitleText)
                        }
                    }

                    Spacer(minLength: 8)

                    trailingIndicator
                }

                if isNumeric && !isSkipped {
                    LinearProgressBar(percent: item.progressRatio)
                }
            }
            .padding(14)
            .background(
                (isNumeric && !item.isCompleted ? Color.SecondaryBackground : Color.TertiaryBackground),
                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(Color.Outline, lineWidth: 1)
            }
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: item.isCompleted)
            .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: isSkipped)
        }
        .buttonStyle(HabitRowButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(accessibilityStatusText)
    }

    private var accessibilityStatusText: String {
        if isSkipped { return String(localized: "Skipped") }
        if isNumeric {
            let current = NumericStepperSheet.formatNumber(item.currentValue)
            let target = NumericStepperSheet.formatNumber(item.habit.targetValue)
            return String(localized: "\(current) of \(target) \(item.habit.unit)")
                .trimmingCharacters(in: .whitespaces)
        }
        return item.isCompleted ? String(localized: "Completed") : String(localized: "Not completed")
    }

    @ViewBuilder
    private var trailingIndicator: some View {
        if isSkipped {
            Text("Skipped")
                .font(.app(.caption2, weight: .semibold))
                .foregroundColor(Color.SubtitleText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.SecondaryBackground, in: Capsule())
        } else if isNumeric {
            let current = NumericStepperSheet.formatNumber(item.currentValue)
            let target = NumericStepperSheet.formatNumber(item.habit.targetValue)
            Text("\(current)/\(target)\(item.habit.unit.isEmpty ? "" : " \(item.habit.unit)")")
                .font(.app(.caption, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText(value: item.currentValue))
                .foregroundColor(item.isCompleted ? Color.AccentLimeInk : Color.AccentLimeText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    item.isCompleted ? Color.AccentLime : Color.AccentLime.opacity(0.16),
                    in: Capsule()
                )
        } else {
            CheckpointView(isCompleted: item.isCompleted)
        }
    }
}
