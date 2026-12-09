import DaymarkCore
import SwiftUI

private enum ContentActiveSheet: String, Identifiable {
    case newHabit
    case manageHabits

    var id: String { rawValue }
}

struct ContentView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var currentTab: DaymarkTab
    @Binding var deepLinkedHabitId: UUID?
    @Binding var deepLinkedGoalId: UUID?
    @Binding var shouldOpenNewGoal: Bool

    @AppStorage(
        AppGroupConfig.DefaultsKey.appFont,
        store: AppGroupConfig.sharedDefaults
    ) private var appFontRaw: Int = AppFont.sfProRounded.rawValue

    @State private var activeSheet: ContentActiveSheet?
    @State private var createKind: CreateEntryKind = .habit
    @State private var settingsPath = NavigationPath()
    @State private var scrollTriggers: [DaymarkTab: Int] = [:]

    private var showsTabBar: Bool {
        !(currentTab == .settings && !settingsPath.isEmpty)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.PrimaryBackground.ignoresSafeArea()

            ZStack {
                tabLayer(for: .today) {
                    TodayView(
                        deepLinkedHabitId: $deepLinkedHabitId,
                        deepLinkedGoalId: $deepLinkedGoalId,
                        scrollToTopTrigger: scrollTriggers[.today, default: 0],
                        onOpenCatalog: { activeSheet = .manageHabits },
                        onAddHabit: {
                            createKind = .habit
                            activeSheet = .newHabit
                        }
                    )
                    .id("today-\(appFontRaw)")
                }

                tabLayer(for: .insights) {
                    InsightsView(
                        scrollToTopTrigger: scrollTriggers[.insights, default: 0]
                    )
                    .id("insights-\(appFontRaw)")
                }

                tabLayer(for: .history) {
                    HistoryView(
                        scrollToTopTrigger: scrollTriggers[.history, default: 0],
                        onOpenCatalog: { activeSheet = .manageHabits }
                    )
                    .id("history-\(appFontRaw)")
                }

                tabLayer(for: .settings) {
                    SettingsView(
                        path: $settingsPath,
                        scrollToTopTrigger: scrollTriggers[.settings, default: 0],
                        onOpenCatalog: { activeSheet = .manageHabits }
                    )
                }
            }
            .animation(
                reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.88),
                value: currentTab
            )

            if showsTabBar {
                CustomTabBar(
                    currentTab: $currentTab,
                    onTapPlus: { activeSheet = .newHabit },
                    onReselectTab: { tab in
                        scrollTriggers[tab, default: 0] += 1
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            ToastWindowOverlay()
        }
        .animation(.easeOut(duration: 0.2), value: showsTabBar)
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .onChange(of: deepLinkedHabitId, initial: true) { _, newId in
            guard newId != nil else { return }
            activeSheet = nil
            if !settingsPath.isEmpty { settingsPath = NavigationPath() }
        }
        .onChange(of: deepLinkedGoalId, initial: true) { _, newId in
            guard newId != nil else { return }
            activeSheet = nil
            if !settingsPath.isEmpty { settingsPath = NavigationPath() }
        }
        .onChange(of: shouldOpenNewGoal, initial: true) { _, openNew in
            guard openNew else { return }
            if !settingsPath.isEmpty { settingsPath = NavigationPath() }
            currentTab = .today
            createKind = .goal
            activeSheet = .newHabit
            shouldOpenNewGoal = false
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .newHabit:
                Group {
                    switch createKind {
                    case .habit:
                        HabitEditorSheet(habitToEdit: nil, createKind: $createKind)
                    case .goal:
                        GoalEditorSheet(goalToEdit: nil, createKind: $createKind)
                    }
                }
                .environment(store)
            case .manageHabits:
                NavigationStack {
                    HabitsCatalogView()
                }
                .environment(store)
            }
        }
    }

    @ViewBuilder
    private func tabLayer<Content: View>(
        for tab: DaymarkTab,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isActive = currentTab == tab
        let offsetX: CGFloat = {
            if isActive || reduceMotion { return 0 }
            return tab.index < currentTab.index ? -14 : 14
        }()

        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(isActive ? 1 : 0)
            .offset(x: offsetX)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
            .zIndex(isActive ? 1 : 0)
    }
}
