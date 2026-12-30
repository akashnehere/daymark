import DaymarkCore
import Foundation
import LocalAuthentication
import Observation
import SwiftUI

@Observable
@MainActor
final class AppLockManager {
    private(set) var isLocked: Bool = false
    private(set) var isAuthenticating: Bool = false
    private(set) var authError: String?

    private var backgroundedAt: Date?
    private var resignedForAuthentication = false
    private var hasEvaluatedInitialLaunch = false

    var isEnabled: Bool {
        get {
            AppGroupConfig.sharedDefaults?.bool(forKey: AppGroupConfig.DefaultsKey.appLockEnabled) ?? false
        }
        set {
            AppGroupConfig.sharedDefaults?.set(newValue, forKey: AppGroupConfig.DefaultsKey.appLockEnabled)
            if !newValue {
                isLocked = false
                authError = nil
                backgroundedAt = nil
                resignedForAuthentication = false
            }
        }
    }

    var gracePeriod: AppLockGracePeriod {
        get {
            let raw = AppGroupConfig.sharedDefaults?.integer(forKey: AppGroupConfig.DefaultsKey.appLockGracePeriod) ?? 0
            return AppLockGracePeriod(rawValue: raw) ?? .immediately
        }
        set {
            AppGroupConfig.sharedDefaults?.set(newValue.rawValue, forKey: AppGroupConfig.DefaultsKey.appLockGracePeriod)
        }
    }

    var isFaceID: Bool {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
        return context.biometryType == .faceID
    }

    var biometryLabel: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
        switch context.biometryType {
        case .faceID: return String(localized: "Face ID")
        case .touchID: return String(localized: "Touch ID")
        case .opticID: return String(localized: "Optic ID")
        default: return String(localized: "Passcode")
        }
    }

    func evaluateOnLaunchIfNeeded() {
        guard !hasEvaluatedInitialLaunch else { return }
        hasEvaluatedInitialLaunch = true

        if AppLockPolicy.shouldLockOnColdLaunch(isEnabled: isEnabled) {
            isLocked = true
            Task { await authenticate() }
        }
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .inactive:
            if isAuthenticating {
                resignedForAuthentication = true
            }
        case .background:
            resignedForAuthentication = false
            backgroundedAt = .now
            if isEnabled && gracePeriod == .immediately {
                isLocked = true
            }
        case .active:
            if resignedForAuthentication {
                resignedForAuthentication = false
                backgroundedAt = nil
                return
            }

            let leftAt = backgroundedAt
            backgroundedAt = nil

            if isLocked {
                if !isAuthenticating {
                    Task { await authenticate() }
                }
            } else if AppLockPolicy.shouldLockOnReturnFromBackground(
                isEnabled: isEnabled,
                gracePeriod: gracePeriod,
                backgroundedAt: leftAt
            ) {
                isLocked = true
                Task { await authenticate() }
            }
        @unknown default:
            break
        }
    }

    func authenticate() async {
        guard isEnabled, !isAuthenticating else { return }
        isAuthenticating = true
        resignedForAuthentication = true
        authError = nil
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedCancelTitle = String(localized: "Cancel")

        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            authError = error?.localizedDescription ?? String(localized: "Authentication unavailable on this device.")
            return
        }

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: String(localized: "Unlock DayMark to view your habits.")
            )
            if success {
                isLocked = false
                backgroundedAt = nil
            }
        } catch {
            authError = String(localized: "Authentication canceled. Tap Unlock to try again.")
        }
    }
}
