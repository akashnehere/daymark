import DaymarkCore
import SwiftUI

struct HabitsCatalogView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var editingHabit: Habit?
    @State private var editingGoal: Goal?
    @State private var showNewSheet = false
    @State private var createKind: CreateEntryKind = .habit

    private var activeGoals: [Goal] {
        store.snapshot.goals.filter { $0.status == .active }
    }

    private var finishedGoals: [Goal] {
        store.snapshot.goals.filter { $0.status != .active }
    }

    private var activeHabits: [Habit] {
        store.snapshot.habits.filter { $0.status == .active }
    }

    private var pausedOrArchived: [Habit] {
        store.snapshot.habits.filter { $0.status != .active }
    }

    var body: some View {
        List {
            if !activeGoals.isEmpty {
                Section("Active Goals") {
                    ForEach(activeGoals) { goal in
                        goalRow(goal)
                    }
                }
            }

            if !finishedGoals.isEmpty {
                Section("Completed & Archived Goals") {
                    ForEach(finishedGoals) { goal in
                        goalRow(goal)
                    }
                }
            }

            if !activeHabits.isEmpty {
                Section("Active Habits") {
                    ForEach(activeHabits) { habit in
                        habitRow(habit)
                    }
                }
            }

            if !pausedOrArchived.isEmpty {
                Section("Paused & Archived Habits") {
                    ForEach(pausedOrArchived) { habit in
                        habitRow(habit)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.PrimaryBackground)
        .navigationTitle("Goals & Habits")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    createKind = .habit
                    showNewSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("New Habit or Goal")
            }
        }
        .sheet(item: $editingHabit) { habit in
            HabitEditorSheet(habitToEdit: habit)
                .environment(store)
        }
        .sheet(item: $editingGoal) { goal in
            GoalEditorSheet(goalToEdit: goal)
                .environment(store)
        }
        .sheet(isPresented: $showNewSheet) {
            Group {
                switch createKind {
                case .habit:
                    HabitEditorSheet(habitToEdit: nil, createKind: $createKind)
                case .goal:
                    GoalEditorSheet(goalToEdit: nil, createKind: $createKind)
                }
            }
            .environment(store)
        }
    }

    private func goalRow(_ goal: Goal) -> some View {
        Button {
            editingGoal = goal
        } label: {
            HStack(spacing: 12) {
                Image(systemName: goal.symbolName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: goal.colorHex))
                    .frame(width: 30, height: 30)
                    .background(
                        Color(hex: goal.colorHex).opacity(0.20),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.name)
                        .font(.app(.body, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                    let daysLeft = goal.daysRemaining(from: store.todayKey)
                    let countdownLabel = daysLeft >= 0 ? "\(daysLeft)d left" : "Ended"
                    Text("\(goal.progressPercent(on: store.todayKey))% · \(countdownLabel)")
                        .font(.app(.caption))
                        .monospacedDigit()
                        .foregroundColor(Color.SubtitleText)
                }

                Spacer()

                if goal.status != .active {
                    Text(goal.status.rawValue.capitalized)
                        .font(.app(.caption2, weight: .bold))
                        .foregroundColor(Color.AccentLimeText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.AccentLime.opacity(0.16), in: Capsule())
                }
            }
        }
        .listRowBackground(Color.TertiaryBackground)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                store.deleteGoal(id: goal.id)
            } label: {
                Label("Delete", systemImage: "trash")
            }

            if goal.status == .active {
                Button {
                    store.setGoalStatus(id: goal.id, status: .completed)
                } label: {
                    Label("Complete", systemImage: "checkmark")
                }
                .tint(Color.AccentLime)
            } else {
                Button {
                    store.setGoalStatus(id: goal.id, status: .active)
                } label: {
                    Label("Reopen", systemImage: "arrow.uturn.backward")
                }
                .tint(Color.WarningAmber)
            }
        }
    }

    private func habitRow(_ habit: Habit) -> some View {
        Button {
            editingHabit = habit
        } label: {
            HStack(spacing: 12) {
                Image(systemName: habit.symbolName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: habit.colorHex))
                    .frame(width: 30, height: 30)
                    .background(
                        Color(hex: habit.colorHex).opacity(0.20),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name)
                        .font(.app(.body, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                    Text(habit.trackingType.rawValue.capitalized)
                        .font(.app(.caption))
                        .foregroundColor(Color.SubtitleText)
                }

                Spacer()

                if habit.status != .active {
                    Text(habit.status.rawValue.capitalized)
                        .font(.app(.caption2, weight: .bold))
                        .foregroundColor(Color.SubtitleText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.SecondaryBackground, in: Capsule())
                }
            }
        }
        .listRowBackground(Color.TertiaryBackground)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                store.deleteHabit(id: habit.id)
            } label: {
                Label("Delete", systemImage: "trash")
            }

            if habit.status == .active {
                Button {
                    store.setHabitStatus(id: habit.id, status: .paused)
                } label: {
                    Label("Pause", systemImage: "pause")
                }
                .tint(Color.WarningAmber)
            } else {
                Button {
                    store.setHabitStatus(id: habit.id, status: .active)
                } label: {
                    Label("Resume", systemImage: "play")
                }
                .tint(Color.AccentLime)
            }
        }
    }
}
