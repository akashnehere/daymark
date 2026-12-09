import Foundation

/// Code-level feature switch between local/folder backups (no paid Apple Developer account needed)
/// and native Apple CloudKit sync (requires paid Apple Developer Program + iCloud capability).
public enum SyncBackendMode: String, Codable, Sendable, CaseIterable {
    /// Rolling local JSON snapshots plus optional user-selected Files/iCloud Drive folder sync.
    case local
    /// Native CloudKit private-database backup/sync (dark feature until enabled in code + entitlements).
    case iCloud
}

public enum SyncConfiguration {
    /// Toggle this single switch in code to `.iCloud` when you have a paid Apple Developer account
    /// and add the iCloud -> CloudKit capability to `Daymark.entitlements`.
    #if DAYMARK_ICLOUD_SYNC
    public static let activeMode: SyncBackendMode = .iCloud
    #else
    public static let activeMode: SyncBackendMode = .local
    #endif

    /// Controls whether automatic backups run in the background and appear in Settings -> Backups.
    public static let isAutoBackupEnabled: Bool = true

    /// Keep `true` to expose Auto-Backup & Sync in Settings, or `false` to run backups completely silently.
    public static let showBackupSettingsInUI: Bool = true

    public static let maxRetainedAutoBackups: Int = 10
    public static let iCloudContainerIdentifier: String = "iCloud.com.akashnehere.daymark"

    public static var isCloudKitEnabled: Bool {
        activeMode == .iCloud
    }
}
