import Foundation

public enum AppLockGracePeriod: Int, CaseIterable, Codable, Identifiable, Sendable {
    case immediately = 0
    case oneMinute = 1
    case fiveMinutes = 5
    case fifteenMinutes = 15

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .immediately: return "Immediately"
        case .oneMinute: return "1 minute"
        case .fiveMinutes: return "5 minutes"
        case .fifteenMinutes: return "15 minutes"
        }
    }

    public var durationSeconds: TimeInterval {
        TimeInterval(rawValue * 60)
    }
}

public enum AppLockPolicy {
    public static func shouldLockOnColdLaunch(isEnabled: Bool) -> Bool {
        isEnabled
    }

    /// Evaluates whether returning from `.background` should re-lock the app.
    ///
    /// A `nil` `backgroundedAt` means the app only became `.inactive` (for example,
    /// while presenting the Face ID prompt or Control Center) and never left to background.
    public static func shouldLockOnReturnFromBackground(
        isEnabled: Bool,
        gracePeriod: AppLockGracePeriod,
        backgroundedAt: Date?,
        now: Date = .now
    ) -> Bool {
        guard isEnabled, let backgroundedAt else { return false }
        let elapsed = now.timeIntervalSince(backgroundedAt)
        return elapsed >= gracePeriod.durationSeconds
    }
}
