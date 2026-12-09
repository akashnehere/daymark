import DaymarkCore
import SwiftUI

struct TodayView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var deepLinkedHabitId: UUID?
    @Binding var deepLinkedGoalId: UUID?
    var scrollToTopTrigger: Int = 0
    var onOpenCatalog: () -> Void
    var onAddHabit: () -> Void

    @State private var stepperItem: TodayHabitItem?
    @State private var habitToEdit: Habit?
    @State private var goalForProgress: Goal?
    @State private var goalToEdit: Goal?

    private var activeGoals: [Goal] {
        store.snapshot.goals.filter { $0.status == .active }
    }

    private var summary: DailyDashboardSummary {
        store.todaySummary
    }

    private var bestCurrentStreak: Int {
        summary.items.map(\.streak.currentStreak).max() ?? 0
    }

    private var formattedHeaderDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, d MMMM"
        return formatter.string(from: store.todayKey.startOfDay()).uppercased()
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ScrollTopAnchor()

                VStack(alignment: .leading, spacing: 18) {
                    headerRow

                    if store.snapshot.habits.isEmpty && store.snapshot.goals.isEmpty {
                        firstLaunchEmptyState
                    } else {
                        if !activeGoals.isEmpty {
                            goalsListSection
                        }

                        if store.snapshot.habits.isEmpty {
                            // Goals-only workspace still stays clean without blocking Today
                            EmptyView()
                        } else if summary.items.isEmpty {
                            restDayCard
                        } else {
                            dailyProgressCard
                            habitsListSection
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
            }
        }
        .background(Color.PrimaryBackground.ignoresSafeArea())
        .tabBarClearance()
        .scrollToTop(trigger: scrollToTopTrigger)
        .sheet(item: $stepperItem) { item in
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
            .presentationDetents([.height(360)])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $habitToEdit) { habit in
            HabitEditorSheet(habitToEdit: habit)
                .environment(store)
        }
        .sheet(item: $goalToEdit) { goal in
            GoalEditorSheet(goalToEdit: goal)
                .environment(store)
        }
        .sheet(item: $goalForProgress) { goal in
            GoalProgressSheet(
                goal: goal,
                today: store.todayKey,
                onUpdate: { newValue, explicitStatus in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.40, dampingFraction: 0.84)) {
                        store.updateGoalProgress(id: goal.id, currentValue: newValue, status: explicitStatus)
                    }
                },
                onEdit: {
                    goalToEdit = goal
                }
            )
            .presentationDetents([.height(360)])
            .presentationDragIndicator(.visible)
        }
        .onChange(of: deepLinkedHabitId, initial: true) { _, newId in
            guard let newId else { return }
            if !summary.items.contains(where: { $0.habit.id == newId }) {
                store.refreshFromDisk()
            }
            if let item = summary.items.first(where: { $0.habit.id == newId }) {
                if item.habit.trackingType == .checkbox {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82)) {
                        store.toggleCheckbox(habitId: item.habit.id, on: store.todayKey)
                    }
                } else {
                    stepperItem = item
                }
            }
            deepLinkedHabitId = nil
        }
        .onChange(of: deepLinkedGoalId, initial: true) { _, newGoalId in
            guard let newGoalId else { return }
            if !store.snapshot.goals.contains(where: { $0.id == newGoalId }) {
                store.refreshFromDisk()
            }
            if let goal = store.snapshot.goals.first(where: { $0.id == newGoalId }) {
                if goal.progressMode == .target {
                    goalForProgress = goal
                } else {
                    goalToEdit = goal
                }
            }
            deepLinkedGoalId = nil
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

    private var goalsListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("GOALS · \(activeGoals.count) ACTIVE")
                .font(.app(.caption2, weight: .bold))
                .tracking(0.9)
                .foregroundColor(Color.SubtitleText)

            LazyVStack(spacing: 10) {
                ForEach(activeGoals) { goal in
                    TodayGoalCard(goal: goal, today: store.todayKey) {
                        HapticsManager.impact(.light)
                        if goal.progressMode == .target {
                            goalForProgress = goal
                        } else {
                            goalToEdit = goal
                        }
                    }
                    .contextMenu {
                        Button {
                            goalToEdit = goal
                        } label: {
                            Label("Edit Goal", systemImage: "pencil")
                        }

                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82)) {
                                store.setGoalStatus(id: goal.id, status: .completed)
                            }
                        } label: {
                            Label("Mark Complete", systemImage: "checkmark.circle")
                        }

                        Button(role: .destructive) {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82)) {
                                store.deleteGoal(id: goal.id)
                            }
                        } label: {
                            Label("Delete Goal", systemImage: "trash")
                        }
                    }
                }
            }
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

                Text("\(summary.percentageInt)%")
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
                            habitToEdit = item.habit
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
            stepperItem = item
        }
    }

    private func progressStatusCopy(done: Int, total: Int) -> String {
        if total == 0 { return "No habits scheduled." }
        if done == 0 { return "Tap any habit below to begin." }
        if done == total { return "Every scheduled habit is complete." }
        let remaining = total - done
        return "\(remaining) more \(remaining == 1 ? "habit" : "habits") to complete today."
    }
}

private struct TodayGoalCard: View {
    let goal: Goal
    let today: LocalDateKey
    let onTap: () -> Void

    private var goalColor: Color {
        Color(hex: goal.colorHex)
    }

    private var countdownText: String {
        let startsIn = goal.daysUntilStart(from: today)
        if startsIn > 0 {
            return "Starts in \(startsIn)d"
        }
        let daysLeft = goal.daysRemaining(from: today)
        if daysLeft > 0 { return "\(daysLeft)d left" }
        if daysLeft == 0 { return "Ends today" }
        return "Overdue"
    }

    private var subtitleText: String {
        let endLabel = goal.endDate.startOfDay().formatted(date: .abbreviated, time: .omitted)
        let pct = goal.progressPercent(on: today)
        if goal.progressMode == .target {
            let current = NumericStepperSheet.formatNumber(goal.currentValue)
            let target = NumericStepperSheet.formatNumber(goal.targetValue)
            let unitPart = goal.unit.isEmpty ? "" : " \(goal.unit)"
            return "\(current)/\(target)\(unitPart) · \(pct)% · Ends \(endLabel)"
        }
        return "\(pct)% · Ends \(endLabel)"
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: goal.symbolName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(goalColor)
                        .frame(width: 34, height: 34)
                        .background(
                            goalColor.opacity(0.20),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.name)
                            .font(.app(.body, weight: .semibold))
                            .foregroundColor(Color.PrimaryText)
                            .lineLimit(1)

                        Text(subtitleText)
                            .font(.app(.caption, weight: .medium))
                            .monospacedDigit()
                            .foregroundColor(Color.SubtitleText)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    Text(countdownText)
                        .font(.app(.caption, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(goal.daysRemaining(from: today) <= 1 ? Color.AccentLimeInk : Color.AccentLimeText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            goal.daysRemaining(from: today) <= 1 ? Color.AccentLime : Color.AccentLime.opacity(0.16),
                            in: Capsule()
                        )
                }

                LinearProgressBar(percent: goal.progressRatio(on: today))
            }
            .padding(14)
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(Color.Outline, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(HabitRowButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(countdownText), \(goal.progressPercent(on: today)) percent")
    }
}

private struct TodayHabitRow: View {
    let item: TodayHabitItem
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            let unitSuffix = item.streak.unit == .weeks ? "w" : "d"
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
        if isSkipped { return "Skipped" }
        if isNumeric {
            return "\(NumericStepperSheet.formatNumber(item.currentValue)) of \(NumericStepperSheet.formatNumber(item.habit.targetValue)) \(item.habit.unit)"
        }
        return item.isCompleted ? "Completed" : "Not completed"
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
