import Foundation

/// Curated 24-color palette for habit customization.
public enum HabitPalette {
    public static let accentLimeHex = "#C4F36B"

    public static let colors: [String] = [
        "#279AF4",
        "#EC7A58",
        "#A6678A",
        "#C56AF7",
        "#6E7BF1",
        "#F3BF56",
        "#ED80A2",
        "#F6D24A",
        "#E34D63",
        "#61C7FA",
        "#7014F5",
        "#EB7068",
        "#84B4EB",
        "#4088AD",
        "#B8D6FA",
        "#C38D5D",
        "#A0ACF9",
        "#7CB0AA",
        "#F6D489",
        "#88997A",
        "#F1AF8A",
        "#2D4B7B",
        "#5FAF9F",
        "#D46D7F"
    ]

    /// Returns the first palette hex not currently used; wraps around once all 24 are taken.
    public static func nextHabitColour(used: [String]) -> String {
        let normalizedUsed = Set(used.map { $0.uppercased() })
        if let unused = colors.first(where: { !normalizedUsed.contains($0.uppercased()) }) {
            return unused
        }
        return colors[used.count % colors.count]
    }
}

/// Shared App Group identifiers, storage locations, and `UserDefaults` keys.
public enum AppGroupConfig {
    public static let suiteName = "group.com.akashnehere.daymark"
    public static let databaseFilename = "daymark.sqlite"
    public static let databaseChangedDarwinNotification = "com.akashnehere.daymark.databaseDidChange"

    public enum DefaultsKey {
        public static let appFont = "appFont"
        public static let colourScheme = "colourScheme"
        public static let firstWeekday = "firstWeekday"
        public static let haptics = "haptics"
        public static let appLockEnabled = "appLockEnabled"
        public static let appLockGracePeriod = "appLockGracePeriod"
        public static let lockScreenPrivacy = "lockScreenPrivacy"
        public static let quickCheckInFeedback = "quickCheckInFeedback"
    }

    private static let hasAppGroupContainer: Bool = {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suiteName) != nil
    }()

    public static var sharedDefaults: UserDefaults? {
        if hasAppGroupContainer, let defaults = UserDefaults(suiteName: suiteName) {
            return defaults
        }
        return .standard
    }

    public static func databaseURL(
        fileManager: FileManager = .default,
        fallbackDirectory: URL? = nil
    ) -> URL {
        if let containerURL = fileManager.containerURL(forSecurityApplicationGroupIdentifier: suiteName) {
            return containerURL.appendingPathComponent(databaseFilename)
        }
        let base = fallbackDirectory ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let dir = base.appendingPathComponent("Daymark", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(databaseFilename)
    }
}
