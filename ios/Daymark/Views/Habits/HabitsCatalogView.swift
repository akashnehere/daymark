import DaymarkCore
import SwiftUI

struct HabitsCatalogView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var editingHabit: Habit?
    @State private var showNewSheet = false

    private var activeHabits: [Habit] {
        store.snapshot.habits.filter { $0.status == .active }
    }

    private var pausedOrArchived: [Habit] {
        store.snapshot.habits.filter { $0.status != .active }
    }

    var body: some View {
        List {
            if !activeHabits.isEmpty {
                Section("Active Habits") {
                    ForEach(activeHabits) { habit in
                        habitRow(habit)
                    }
                }
            }

            if !pausedOrArchived.isEmpty {
                Section("Paused & Archived") {
                    ForEach(pausedOrArchived) { habit in
                        habitRow(habit)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.PrimaryBackground)
        .navigationTitle("Habits")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showNewSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("New Habit")
            }
        }
        .sheet(item: $editingHabit) { habit in
            HabitEditorSheet(habitToEdit: habit)
                .environment(store)
        }
        .sheet(isPresented: $showNewSheet) {
            HabitEditorSheet(habitToEdit: nil)
                .environment(store)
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
                    Text(LocalizedStringKey(habit.trackingType.rawValue.capitalized))
                        .font(.app(.caption))
                        .foregroundColor(Color.SubtitleText)
                }

                Spacer()

                if habit.status != .active {
                    Text(LocalizedStringKey(habit.status.rawValue.capitalized))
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
