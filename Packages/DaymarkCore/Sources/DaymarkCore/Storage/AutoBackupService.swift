import Foundation

public struct AutoBackupEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let url: URL
    public let createdAt: Date
    public let habitCount: Int
    public let logCount: Int
    public let byteCount: Int

    public init(
        id: String,
        url: URL,
        createdAt: Date,
        habitCount: Int,
        logCount: Int,
        byteCount: Int
    ) {
        self.id = id
        self.url = url
        self.createdAt = createdAt
        self.habitCount = habitCount
        self.logCount = logCount
        self.byteCount = byteCount
    }
}

/// Manages rolling atomic JSON backup snapshots on disk and optional mirror folders.
public enum AutoBackupService {
    private static let filePrefix = "daymark-auto-"
    private static let latestMirrorFilename = "daymark-latest-backup.json"

    public static func defaultBackupDirectory(fileManager: FileManager = .default) -> URL {
        let base = AppGroupConfig.databaseURL(fileManager: fileManager).deletingLastPathComponent()
        let dir = base.appendingPathComponent("AutoBackups", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @discardableResult
    public static func writeSnapshot(
        from repository: HabitRepository,
        into directory: URL = defaultBackupDirectory(),
        maxRetained: Int = SyncConfiguration.maxRetainedAutoBackups,
        mirrorDirectory: URL? = nil,
        force: Bool = false,
        fileManager: FileManager = .default
    ) throws -> AutoBackupEntry? {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        let backup = try repository.exportBackup()
        guard !backup.habits.isEmpty || !backup.goals.isEmpty || !backup.logs.isEmpty || force else {
            return nil
        }

        if !force, let latest = listBackups(in: directory, fileManager: fileManager).first,
           let previous = try? loadBackup(at: latest.url),
           hasIdenticalContent(previous, backup) {
            if let mirrorDirectory {
                let encoded = try BackupCodec.encode(backup)
                try writeMirror(encoded, into: mirrorDirectory, fileManager: fileManager)
            }
            return latest
        }

        let data = try BackupCodec.encode(backup)
        let filename = "\(filePrefix)\(timestampString(from: backup.exportedAt)).json"
        let destination = directory.appendingPathComponent(filename)
        try data.write(to: destination, options: .atomic)

        if let mirrorDirectory {
            try writeMirror(data, into: mirrorDirectory, fileManager: fileManager)
        }

        pruneOldBackups(in: directory, keep: max(1, maxRetained), fileManager: fileManager)

        return AutoBackupEntry(
            id: filename,
            url: destination,
            createdAt: backup.exportedAt,
            habitCount: backup.habits.count,
            logCount: backup.logs.count,
            byteCount: data.count
        )
    }

    public static func listBackups(
        in directory: URL = defaultBackupDirectory(),
        fileManager: FileManager = .default
    ) -> [AutoBackupEntry] {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return urls
            .filter { $0.lastPathComponent.hasPrefix(filePrefix) && $0.pathExtension == "json" }
            .compactMap { url -> AutoBackupEntry? in
                guard let decoded = try? loadBackup(at: url) else { return nil }
                let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                let size = values?.fileSize ?? ((try? Data(contentsOf: url).count) ?? 0)
                return AutoBackupEntry(
                    id: url.lastPathComponent,
                    url: url,
                    createdAt: decoded.exportedAt,
                    habitCount: decoded.habits.count,
                    logCount: decoded.logs.count,
                    byteCount: size
                )
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    public static func loadBackup(at url: URL) throws -> DaymarkBackup {
        let data = try Data(contentsOf: url)
        return try BackupCodec.decodeAndValidate(data)
    }

    public static func loadMirroredBackup(
        in mirrorDirectory: URL,
        fileManager: FileManager = .default
    ) throws -> DaymarkBackup? {
        let target = mirrorDirectory.appendingPathComponent(latestMirrorFilename)
        guard fileManager.fileExists(atPath: target.path) else { return nil }
        return try loadBackup(at: target)
    }

    public static func hasIdenticalContent(_ lhs: DaymarkBackup, _ rhs: DaymarkBackup) -> Bool {
        let fixedLHS = DaymarkBackup(
            schemaVersion: lhs.schemaVersion,
            exportedAt: .distantPast,
            categories: lhs.categories,
            habits: lhs.habits,
            schedules: lhs.schedules,
            logs: lhs.logs,
            reminders: lhs.reminders,
            goals: lhs.goals,
            settings: lhs.settings
        )
        let fixedRHS = DaymarkBackup(
            schemaVersion: rhs.schemaVersion,
            exportedAt: .distantPast,
            categories: rhs.categories,
            habits: rhs.habits,
            schedules: rhs.schedules,
            logs: rhs.logs,
            reminders: rhs.reminders,
            goals: rhs.goals,
            settings: rhs.settings
        )
        guard let lhsData = try? BackupCodec.encode(fixedLHS),
              let rhsData = try? BackupCodec.encode(fixedRHS) else {
            return false
        }
        return lhsData == rhsData
    }

    private static func writeMirror(
        _ data: Data,
        into mirrorDirectory: URL,
        fileManager: FileManager
    ) throws {
        try fileManager.createDirectory(at: mirrorDirectory, withIntermediateDirectories: true)
        let target = mirrorDirectory.appendingPathComponent(latestMirrorFilename)
        try data.write(to: target, options: .atomic)
    }

    private static func pruneOldBackups(
        in directory: URL,
        keep: Int,
        fileManager: FileManager
    ) {
        let entries = listBackups(in: directory, fileManager: fileManager)
        guard entries.count > keep else { return }
        for obsolete in entries.dropFirst(keep) {
            try? fileManager.removeItem(at: obsolete.url)
        }
    }

    private static func timestampString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss-SSS"
        return formatter.string(from: date)
    }
}
