import DaymarkCore
import SwiftUI

private enum ContentActiveSheet: String, Identifiable {
    case newHabit
    case manageHabits

    var id: String { rawValue }
}

struct ContentView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(AppLockManager.self) private var appLock
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var currentTab: DaymarkTab
    @Binding var deepLinkedHabitId: UUID?

    @AppStorage(
        AppGroupConfig.DefaultsKey.appFont,
        store: AppGroupConfig.sharedDefaults
    ) private var appFontRaw: Int = AppFont.sfProRounded.rawValue

    @State private var activeSheet: ContentActiveSheet?
    @State private var settingsPath = NavigationPath()
    @State private var scrollTriggers: [DaymarkTab: Int] = [:]
    @State private var unseenWhatsNew: [WhatsNewRelease] = []
    @State private var showWhatsNew = false
    @State private var checkedWhatsNew = false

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
                        scrollToTopTrigger: scrollTriggers[.today, default: 0],
                        onOpenCatalog: { activeSheet = .manageHabits },
                        onAddHabit: {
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
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .newHabit:
                HabitEditorSheet(habitToEdit: nil)
                    .environment(store)
            case .manageHabits:
                NavigationStack {
                    HabitsCatalogView()
                }
                .environment(store)
            }
        }
        .sheet(isPresented: $showWhatsNew) {
            WhatsNewSheet(releases: unseenWhatsNew.isEmpty ? WhatsNew.latest : unseenWhatsNew)
        }
        .onAppear {
            presentWhatsNewIfNeeded()
        }
        .onChange(of: appLock.isLocked) { _, locked in
            if !locked {
                presentWhatsNewIfNeeded()
            }
        }
    }

    private func presentWhatsNewIfNeeded() {
        guard !checkedWhatsNew, !appLock.isLocked, deepLinkedHabitId == nil else { return }
        checkedWhatsNew = true
        let unseen = WhatsNew.unseenReleases
        guard !unseen.isEmpty else { return }
        unseenWhatsNew = unseen
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            guard !appLock.isLocked, activeSheet == nil else { return }
            showWhatsNew = true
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
