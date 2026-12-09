import Foundation

public enum BackupError: Error, LocalizedError, Equatable {
    case unsupportedSchemaVersion(Int)
    case emptyHabitName(UUID)
    case invalidTargetValue(UUID)
    case orphanSchedule(UUID)
    case orphanLog(UUID)
    case orphanReminder(UUID)
    case emptyGoalName(UUID)
    case invalidGoalDates(UUID)
    case invalidGoalTargetValue(UUID)

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchemaVersion(let version):
            return "Unsupported backup schema version: \(version)"
        case .emptyHabitName(let id):
            return "Habit \(id.uuidString) has an empty name"
        case .invalidTargetValue(let id):
            return "Habit \(id.uuidString) has an invalid target value"
        case .orphanSchedule(let habitId):
            return "Schedule references unknown habit \(habitId.uuidString)"
        case .orphanLog(let habitId):
            return "Log references unknown habit \(habitId.uuidString)"
        case .orphanReminder(let habitId):
            return "Reminder references unknown habit \(habitId.uuidString)"
        case .emptyGoalName(let id):
            return "Goal \(id.uuidString) has an empty name"
        case .invalidGoalDates(let id):
            return "Goal \(id.uuidString) has an end date before its start date"
        case .invalidGoalTargetValue(let id):
            return "Goal \(id.uuidString) has an invalid target value"
        }
    }
}

public enum BackupCodec {
    public static func encode(_ backup: DaymarkBackup) throws -> Data {
        try validate(backup)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    public static func decodeAndValidate(_ data: Data) throws -> DaymarkBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(DaymarkBackup.self, from: data)
        try validate(backup)
        return backup
    }

    public static func validate(_ backup: DaymarkBackup) throws {
        guard (1...DaymarkBackup.currentSchemaVersion).contains(backup.schemaVersion) else {
            throw BackupError.unsupportedSchemaVersion(backup.schemaVersion)
        }

        var habitIds = Set<UUID>()
        for habit in backup.habits {
            if habit.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw BackupError.emptyHabitName(habit.id)
            }
            if habit.targetValue <= 0 {
                throw BackupError.invalidTargetValue(habit.id)
            }
            habitIds.insert(habit.id)
        }

        for schedule in backup.schedules where !habitIds.contains(schedule.habitId) {
            throw BackupError.orphanSchedule(schedule.habitId)
        }
        for log in backup.logs where !habitIds.contains(log.habitId) {
            throw BackupError.orphanLog(log.habitId)
        }
        for reminder in backup.reminders where !habitIds.contains(reminder.habitId) {
            throw BackupError.orphanReminder(reminder.habitId)
        }

        for goal in backup.goals {
            if goal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw BackupError.emptyGoalName(goal.id)
            }
            if goal.endDate < goal.startDate {
                throw BackupError.invalidGoalDates(goal.id)
            }
            if goal.targetValue <= 0 {
                throw BackupError.invalidGoalTargetValue(goal.id)
            }
        }
    }
}
