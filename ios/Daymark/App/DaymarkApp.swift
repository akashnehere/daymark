import DaymarkCore
import SwiftUI

@main
struct DaymarkApp: App {
    @State private var store = DaymarkStore()
    @State private var appLock = AppLockManager()
    @State private var deepLinkedHabitId: UUID?
    @State private var deepLinkedGoalId: UUID?
    @State private var shouldOpenNewGoal = false
    @State private var pendingDeepLinkURL: URL?
    @State private var currentTab: DaymarkTab = .today

    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(
        AppGroupConfig.DefaultsKey.colourScheme,
        store: AppGroupConfig.sharedDefaults
    ) private var colourSchemeRaw: Int = AppThemeMode.dark.rawValue

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: colourSchemeRaw) ?? .dark
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView(
                    currentTab: $currentTab,
                    deepLinkedHabitId: $deepLinkedHabitId,
                    deepLinkedGoalId: $deepLinkedGoalId,
                    shouldOpenNewGoal: $shouldOpenNewGoal
                )
                .environment(store)
                .environment(appLock)

                if appLock.isLocked {
                    AppLockView(
                        biometryLabel: appLock.biometryLabel,
                        errorMessage: appLock.authError
                    ) {
                        Task { await appLock.authenticate() }
                    }
                    .transition(.opacity)
                }
            }
            .preferredColorScheme(themeMode.colorScheme)
            .onAppear {
                appLock.evaluateOnLaunchIfNeeded()
                ReminderScheduler.shared.onOpenHabit = { habitId in
                    currentTab = .today
                    deepLinkedHabitId = habitId
                }
                ReminderScheduler.shared.onOpenGoal = { goalId in
                    currentTab = .today
                    deepLinkedGoalId = goalId
                }
                Task { await ReminderScheduler.shared.refreshAuthorizationStatus() }
            }
            .onChange(of: scenePhase) { _, newPhase in
                appLock.handleScenePhase(newPhase)
                if newPhase == .active {
                    store.refreshFromDisk()
                    Task {
                        await ReminderScheduler.shared.refreshAuthorizationStatus()
                        await store.syncWithCloudIfEnabled()
                    }
                } else if newPhase == .background {
                    Task { await store.triggerBackupNow() }
                }
            }
            .onChange(of: appLock.isLocked) { _, isLocked in
                if !isLocked, let pending = pendingDeepLinkURL {
                    pendingDeepLinkURL = nil
                    handleDeepLink(pending)
                }
            }
            .onOpenURL { url in
                if appLock.isLocked {
                    pendingDeepLinkURL = url
                } else {
                    handleDeepLink(url)
                }
            }
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "daymark" else { return }
        store.refreshFromDisk()
        switch url.host?.lowercased() {
        case "today":
            currentTab = .today
        case "new-goal":
            currentTab = .today
            shouldOpenNewGoal = true
        case "insights":
            currentTab = .insights
        case "history":
            currentTab = .history
        case "settings":
            currentTab = .settings
        case "habit":
            currentTab = .today
            if let uuidString = url.pathComponents.dropFirst().first,
               let id = UUID(uuidString: uuidString) {
                deepLinkedHabitId = id
            }
        case "goal":
            currentTab = .today
            if let uuidString = url.pathComponents.dropFirst().first,
               let id = UUID(uuidString: uuidString) {
                deepLinkedGoalId = id
            }
        default:
            currentTab = .today
        }
    }
}
