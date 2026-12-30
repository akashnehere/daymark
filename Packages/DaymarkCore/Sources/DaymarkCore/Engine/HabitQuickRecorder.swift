import Foundation

/// Shared actions triggered from notification buttons, inline text input, and notification extensions.
public enum HabitQuickRecordAction: Sendable, Equatable {
    case addDefault
    case addAmount(Double)
    case markComplete
    case skipToday
    case resetToday
    case toggleCheckbox
}

/// Outcome of recording a habit update from a notification surface.
public struct HabitQuickRecordResult: Sendable, Equatable {
    public let habit: Habit
    public let log: HabitLog
    public let deltaApplied: Double?

    public init(habit: Habit, log: HabitLog, deltaApplied: Double?) {
        self.habit = habit
        self.log = log
        self.deltaApplied = deltaApplied
    }
}

/// Deterministic helper shared by `ReminderScheduler` and `DaymarkNotificationExtension`
/// to parse user input and apply habit check-ins against the shared SQLite repository.
public enum HabitQuickRecorder {
    /// Parses positive user-entered numeric text (supporting optional `+` prefix and `.` or `,` separators).
    public static func parsePositiveAmount(_ rawText: String, locale: Locale = .current) -> Double? {
        var cleaned = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("+") {
            cleaned.removeFirst()
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !cleaned.isEmpty else { return nil }

        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        let parsed: Double?
        if let number = formatter.number(from: cleaned)?.doubleValue {
            parsed = number
        } else {
            parsed = Double(cleaned.replacingOccurrences(of: ",", with: "."))
        }

        guard let value = parsed, value.isFinite, value > 0 else {
            return nil
        }
        return ((value * 100).rounded() / 100)
    }

    @discardableResult
    public static func perform(
        _ action: HabitQuickRecordAction,
        habitId: UUID,
        date: LocalDateKey = LocalDateKey(),
        now: Date = .now,
        repository: HabitRepository
    ) throws -> HabitQuickRecordResult? {
        let snapshot = try repository.fetchSnapshot()
        guard let habit = snapshot.habits.first(where: { $0.id == habitId }) else {
            return nil
        }
        let existingLog = snapshot.logsByHabit[habitId]?[date]
        let activeBase = existingLog?.status == .skipped ? 0 : (existingLog?.value ?? 0)

        switch action {
        case .toggleCheckbox:
            let updated = try repository.toggleCheckboxHabit(habitId: habitId, date: date, now: now)
            return HabitQuickRecordResult(habit: habit, log: updated, deltaApplied: nil)

        case .markComplete:
            let value = habit.trackingType == .checkbox ? 1 : max(activeBase, habit.targetValue)
            let updated = try repository.upsertLog(
                habitId: habitId,
                date: date,
                value: value,
                explicitStatus: .completed,
                now: now
            )
            return HabitQuickRecordResult(habit: habit, log: updated, deltaApplied: nil)

        case .skipToday:
            let updated = try repository.upsertLog(
                habitId: habitId,
                date: date,
                value: 0,
                explicitStatus: .skipped,
                now: now
            )
            return HabitQuickRecordResult(habit: habit, log: updated, deltaApplied: nil)

        case .resetToday:
            let updated = try repository.upsertLog(
                habitId: habitId,
                date: date,
                value: 0,
                explicitStatus: .pending,
                now: now
            )
            return HabitQuickRecordResult(habit: habit, log: updated, deltaApplied: nil)

        case .addDefault:
            if habit.trackingType == .checkbox {
                let updated = try repository.upsertLog(
                    habitId: habitId,
                    date: date,
                    value: 1,
                    explicitStatus: .completed,
                    now: now
                )
                return HabitQuickRecordResult(habit: habit, log: updated, deltaApplied: 1)
            }
            let step = habit.resolvedDefaultIncrement
            let nextValue = max(0, ((activeBase + step) * 100).rounded() / 100)
            let status: LogStatus = nextValue >= habit.targetValue ? .completed : .partial
            let updated = try repository.upsertLog(
                habitId: habitId,
                date: date,
                value: nextValue,
                explicitStatus: status,
                now: now
            )
            return HabitQuickRecordResult(habit: habit, log: updated, deltaApplied: step)

        case .addAmount(let delta):
            guard delta.isFinite else { return nil }
            let nextValue = max(0, ((activeBase + delta) * 100).rounded() / 100)
            let derivedStatus: LogStatus
            if nextValue >= habit.targetValue {
                derivedStatus = .completed
            } else if nextValue > 0 {
                derivedStatus = .partial
            } else {
                derivedStatus = .pending
            }
            let updated = try repository.upsertLog(
                habitId: habitId,
                date: date,
                value: nextValue,
                explicitStatus: derivedStatus,
                now: now
            )
            return HabitQuickRecordResult(habit: habit, log: updated, deltaApplied: delta)
        }
    }
}
