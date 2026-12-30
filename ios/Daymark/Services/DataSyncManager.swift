import CloudKit
import DaymarkCore
import Foundation
import Observation

@Observable
@MainActor
final class DataSyncManager {
    enum SyncState: Equatable {
        case idle
        case syncing
        case synced(Date)
        case problem(String)
    }

    static let shared = DataSyncManager()

    private(set) var backups: [AutoBackupEntry] = []
    private(set) var syncState: SyncState = .idle
    private(set) var lastBackupDate: Date?
    private(set) var mirrorFolderName: String?

    private var debounceTask: Task<Void, Never>?

    private enum Keys {
        static let mirrorBookmark = "daymark.sync.mirrorFolderBookmark"
        static let mirrorName = "daymark.sync.mirrorFolderName"
        static let lastBackupTimestamp = "daymark.sync.lastBackupTimestamp"
    }

    private init() {
        mirrorFolderName = AppGroupConfig.sharedDefaults?.string(forKey: Keys.mirrorName)
        if let ts = AppGroupConfig.sharedDefaults?.object(forKey: Keys.lastBackupTimestamp) as? TimeInterval {
            lastBackupDate = Date(timeIntervalSince1970: ts)
        }
        refreshBackups()
    }

    func refreshBackups() {
        backups = AutoBackupService.listBackups()
        if let newest = backups.first?.createdAt {
            lastBackupDate = newest
        }
    }

    func scheduleAutoBackup(repository: HabitRepository) {
        guard SyncConfiguration.isAutoBackupEnabled else { return }
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, let self else { return }
            await self.performBackupNow(repository: repository, force: false)
        }
    }

    func performBackupNow(repository: HabitRepository, force: Bool = true) async {
        guard SyncConfiguration.isAutoBackupEnabled else { return }
        syncState = .syncing

        let mirrorAccess = resolveMirrorDirectory()
        defer {
            if let access = mirrorAccess, access.needsStop {
                access.url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let entry = try AutoBackupService.writeSnapshot(
                from: repository,
                mirrorDirectory: mirrorAccess?.url,
                force: force
            )
            refreshBackups()
            let stamp = entry?.createdAt ?? lastBackupDate ?? .now
            lastBackupDate = stamp
            AppGroupConfig.sharedDefaults?.set(stamp.timeIntervalSince1970, forKey: Keys.lastBackupTimestamp)

            // Dark CloudKit backend: never runs while SyncConfiguration.activeMode == .local.
            if SyncConfiguration.isCloudKitEnabled {
                try await pushBackupToCloudKit(from: repository)
            }

            syncState = .synced(.now)
        } catch {
            syncState = .problem(error.localizedDescription)
        }
    }

    func restoreFromCloudKitIfNeeded(into store: DaymarkStore) async {
        guard SyncConfiguration.isCloudKitEnabled else { return }
        syncState = .syncing
        do {
            guard try await checkCloudKitAccountAvailable() else {
                syncState = .problem(String(localized: "iCloud account unavailable"))
                return
            }
            if let remoteBackup = try await fetchBackupFromCloudKit() {
                let localNewest = backups.first?.createdAt
                let shouldImport = store.snapshot.habits.isEmpty || (localNewest.map { remoteBackup.exportedAt > $0 } ?? true)
                if shouldImport {
                    try store.importBackupData(try BackupCodec.encode(remoteBackup))
                }
            }
            syncState = .synced(.now)
        } catch {
            syncState = .problem(error.localizedDescription)
        }
    }

    func linkMirrorFolder(url: URL) throws {
        let didStart = url.startAccessingSecurityScopedResource()
        defer {
            if didStart { url.stopAccessingSecurityScopedResource() }
        }

        let bookmark = try url.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        AppGroupConfig.sharedDefaults?.set(bookmark, forKey: Keys.mirrorBookmark)
        AppGroupConfig.sharedDefaults?.set(url.lastPathComponent, forKey: Keys.mirrorName)
        mirrorFolderName = url.lastPathComponent
    }

    func unlinkMirrorFolder() {
        AppGroupConfig.sharedDefaults?.removeObject(forKey: Keys.mirrorBookmark)
        AppGroupConfig.sharedDefaults?.removeObject(forKey: Keys.mirrorName)
        mirrorFolderName = nil
    }

    func formattedSummary(for entry: AutoBackupEntry) -> String {
        let kb = max(1, (entry.byteCount + 512) / 1024)
        return String(localized: "\(entry.habitCount) habits · \(entry.logCount) logs · \(kb) KB")
    }

    private func resolveMirrorDirectory() -> (url: URL, needsStop: Bool)? {
        guard let bookmark = AppGroupConfig.sharedDefaults?.data(forKey: Keys.mirrorBookmark) else {
            return nil
        }
        var isStale = false
        guard let resolved = try? URL(
            resolvingBookmarkData: bookmark,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else {
            return nil
        }

        let accessed = resolved.startAccessingSecurityScopedResource()
        if isStale, let refreshed = try? resolved.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            AppGroupConfig.sharedDefaults?.set(refreshed, forKey: Keys.mirrorBookmark)
        }
        return (resolved, accessed)
    }

    // MARK: - Dark CloudKit Backend (Only invoked when SyncConfiguration.isCloudKitEnabled == true)

    private static let cloudRecordType = "DaymarkBackupSnapshot"
    private static let cloudRecordName = "primary_snapshot"

    private func checkCloudKitAccountAvailable() async throws -> Bool {
        let container = CKContainer(identifier: SyncConfiguration.iCloudContainerIdentifier)
        let status = try await container.accountStatus()
        return status == .available
    }

    private func pushBackupToCloudKit(from repository: HabitRepository) async throws {
        guard try await checkCloudKitAccountAvailable() else {
            throw NSError(domain: "DaymarkSync", code: 1, userInfo: [NSLocalizedDescriptionKey: String(localized: "Sign in to iCloud to sync backups.")])
        }

        let backup = try repository.exportBackup()
        let jsonData = try BackupCodec.encode(backup)
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("daymark-ck-upload-\(UUID().uuidString).json")
        try jsonData.write(to: tempURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let database = CKContainer(identifier: SyncConfiguration.iCloudContainerIdentifier).privateCloudDatabase
        let recordID = CKRecord.ID(recordName: Self.cloudRecordName)
        let record = (try? await database.record(for: recordID)) ?? CKRecord(recordType: Self.cloudRecordType, recordID: recordID)
        record["exportedAt"] = backup.exportedAt as NSDate
        record["schemaVersion"] = Int64(backup.schemaVersion) as NSNumber
        record["payload"] = CKAsset(fileURL: tempURL)
        _ = try await database.save(record)
    }

    private func fetchBackupFromCloudKit() async throws -> DaymarkBackup? {
        let database = CKContainer(identifier: SyncConfiguration.iCloudContainerIdentifier).privateCloudDatabase
        let recordID = CKRecord.ID(recordName: Self.cloudRecordName)
        do {
            let record = try await database.record(for: recordID)
            guard let asset = record["payload"] as? CKAsset,
                  let fileURL = asset.fileURL else {
                return nil
            }
            return try AutoBackupService.loadBackup(at: fileURL)
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }
}
