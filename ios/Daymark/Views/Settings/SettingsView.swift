import DaymarkCore
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import WidgetKit

enum SettingsRoute: Hashable {
    case weekStart
    case haptics
    case authentication
    case theme
    case font
    case notifications
    case backups
    case eraseData
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(AppLockManager.self) private var appLock
    @ObservedObject private var reminderScheduler = ReminderScheduler.shared

    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL

    @Binding var path: NavigationPath
    var scrollToTopTrigger: Int = 0
    var onOpenCatalog: () -> Void

    @AppStorage(
        AppGroupConfig.DefaultsKey.colourScheme,
        store: AppGroupConfig.sharedDefaults
    ) private var colourSchemeRaw: Int = AppThemeMode.dark.rawValue

    @AppStorage(
        AppGroupConfig.DefaultsKey.appFont,
        store: AppGroupConfig.sharedDefaults
    ) private var appFontRaw: Int = AppFont.sfProRounded.rawValue

    @AppStorage(
        AppGroupConfig.DefaultsKey.haptics,
        store: AppGroupConfig.sharedDefaults
    ) private var hapticsRaw: Int = HapticIntensity.subtle.rawValue

    @AppStorage(
        AppGroupConfig.DefaultsKey.firstWeekday,
        store: AppGroupConfig.sharedDefaults
    ) private var firstWeekday: Int = 2

    @AppStorage(
        AppGroupConfig.DefaultsKey.lockScreenPrivacy,
        store: AppGroupConfig.sharedDefaults
    ) private var lockScreenPrivacy: Bool = false

    @State private var showExporter = false
    @State private var showImporter = false
    @State private var showWhatsNew = false
    @State private var exportDocument = BackupDocument(data: Data())

    private var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: colourSchemeRaw) ?? .dark
    }

    private var currentFont: AppFont {
        AppFont(rawValue: appFontRaw) ?? .sfProRounded
    }

    private var currentHaptics: HapticIntensity {
        HapticIntensity(rawValue: hapticsRaw) ?? .subtle
    }

    private var languageStatusLabel: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return (locale.localizedString(forIdentifier: code) ?? locale.localizedString(forLanguageCode: code) ?? "English").localizedCapitalized
    }

    private var weekStartLabel: String {
        L10n.foundationWeekdayFullName(firstWeekday, locale: locale)
    }

    private var authStatusLabel: String {
        appLock.isEnabled ? L10n.tr(appLock.gracePeriod.title) : String(localized: "Off")
    }

    private var activeRemindersCount: Int {
        store.snapshot.remindersByHabit.values.filter(\.enabled).count
    }

    private var notificationStatusLabel: String {
        switch reminderScheduler.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return String(localized: "\(activeRemindersCount) active")
        case .denied:
            return String(localized: "Denied")
        case .notDetermined:
            return String(localized: "Off")
        @unknown default:
            return String(localized: "Unknown")
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ScrollTopAnchor()

                    VStack(alignment: .leading, spacing: 20) {
                        Text("Settings.")
                            .font(.app(.largeTitle, weight: .bold))
                            .foregroundColor(Color.PrimaryText)

                    section("GENERAL") {
                        settingsButtonRow(
                            icon: "checklist",
                            iconBg: Color(hex: "#5B8F00"),
                            title: "Manage Habits",
                            trailing: String(localized: "\(store.snapshot.habits.filter { $0.status == .active }.count) active")
                        ) {
                            onOpenCatalog()
                        }

                        divider

                        settingsNavRow(
                            route: .weekStart,
                            icon: "calendar",
                            iconBg: Color(hex: "#279AF4"),
                            title: "Week Starts On",
                            trailing: weekStartLabel
                        )

                        divider

                        settingsNavRow(
                            route: .haptics,
                            icon: "waveform",
                            iconBg: Color(hex: "#C56AF7"),
                            title: "Haptics",
                            trailing: L10n.tr(currentHaptics.title)
                        )

                        divider

                        settingsNavRow(
                            route: .authentication,
                            icon: "faceid",
                            iconBg: Color(hex: "#5FAF9F"),
                            title: "Authentication",
                            trailing: authStatusLabel
                        )

                        divider

                        settingsButtonRow(
                            icon: "globe",
                            iconBg: Color(hex: "#61C7FA"),
                            title: "Language",
                            trailing: languageStatusLabel
                        ) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        }
                    }

                    section("APPEARANCE & WIDGETS") {
                        settingsNavRow(
                            route: .theme,
                            icon: "circle.righthalf.filled",
                            iconBg: Color(hex: "#6E7BF1"),
                            title: "Theme",
                            trailing: L10n.tr(themeMode.title)
                        )

                        divider

                        settingsNavRow(
                            route: .font,
                            icon: "textformat",
                            iconBg: Color(hex: "#F3BF56"),
                            title: "Font",
                            trailing: currentFont.displayName
                        )

                        divider

                        HStack(spacing: 12) {
                            iconBadge("lock.fill", bg: Color(hex: "#EC7A58"))
                            Text("Lock Screen Privacy")
                                .font(.app(.subheadline, weight: .medium))
                                .foregroundColor(Color.PrimaryText)
                            Spacer()
                            Toggle("", isOn: $lockScreenPrivacy)
                                .labelsHidden()
                                .tint(Color.AccentLime)
                                .onChange(of: lockScreenPrivacy) { _, _ in
                                    WidgetCenter.shared.reloadAllTimelines()
                                }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }

                    section("NOTIFICATIONS & DATA") {
                        settingsNavRow(
                            route: .notifications,
                            icon: "bell.badge.fill",
                            iconBg: Color(hex: "#F59E0B"),
                            title: "Notifications",
                            trailing: notificationStatusLabel
                        )

                        if SyncConfiguration.showBackupSettingsInUI {
                            divider

                            settingsNavRow(
                                route: .backups,
                                icon: "arrow.triangle.2.circlepath.icloud.fill",
                                iconBg: Color(hex: "#6E7BF1"),
                                title: "Auto-Backup & Sync",
                                trailing: SyncConfiguration.isCloudKitEnabled ? String(localized: "iCloud") : String(localized: "Local")
                            )
                        }

                        divider

                        settingsButtonRow(
                            icon: "square.and.arrow.up",
                            iconBg: Color(hex: "#61C7FA"),
                            title: "Export JSON Backup",
                            trailing: nil
                        ) {
                            prepareExport()
                        }

                        divider

                        settingsButtonRow(
                            icon: "square.and.arrow.down",
                            iconBg: Color(hex: "#5FAF9F"),
                            title: "Restore from Backup",
                            trailing: nil
                        ) {
                            showImporter = true
                        }

                        divider

                        settingsNavRow(
                            route: .eraseData,
                            icon: "trash.fill",
                            iconBg: Color.AlertRed,
                            title: "Erase All Data",
                            titleColor: Color.AlertRed,
                            trailing: nil
                        )
                    }

                    #if DEBUG
                    section("DEVELOPER (DEBUG ONLY)") {
                        settingsButtonRow(
                            icon: "wand.and.stars",
                            iconBg: Color(hex: "#C56AF7"),
                            title: "Load Sample Routine",
                            trailing: String(localized: "\(7) habits")
                        ) {
                            store.loadSampleRoutine()
                        }
                    }
                    #endif

                    bottomAboutFooter
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                }
            }
            .background(Color.PrimaryBackground.ignoresSafeArea())
            .tabBarClearance()
            .scrollToTop(trigger: scrollToTopTrigger)
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .weekStart:
                    SettingsWeekStartView()
                case .haptics:
                    SettingsHapticsView()
                case .authentication:
                    SettingsAuthenticationView()
                case .theme:
                    SettingsAppearanceView()
                case .font:
                    SettingsFontView()
                case .notifications:
                    SettingsNotificationsView()
                case .backups:
                    SettingsBackupsView()
                case .eraseData:
                    SettingsEraseView()
                }
            }
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "daymark-backup-\(store.todayKey.rawValue)"
        ) { result in
            if case .success = result {
                Toasts.shared.showDone(String(localized: "Backup exported"))
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            handleImport(result)
        }
        .sheet(isPresented: $showWhatsNew) {
            WhatsNewSheet()
        }
    }

    private var bottomAboutFooter: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text("Version \(shortVersion) (\(buildNumber))")
                    .font(.app(.footnote, weight: .medium))
                    .foregroundColor(Color.SubtitleText)

                Text("·")
                    .font(.app(.footnote, weight: .medium))
                    .foregroundColor(Color.SubtitleText)

                Button {
                    HapticsManager.impact(.light)
                    showWhatsNew = true
                } label: {
                    Text("What's New")
                        .font(.app(.footnote, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                }
                .buttonStyle(.plain)
            }

            Text("made with ❤️ by \(Text("Akash").foregroundColor(Color.PrimaryText).fontWeight(.semibold)) from 🇮🇳")
                .foregroundColor(Color.SubtitleText)
                .font(.app(.footnote, weight: .medium))
                .multilineTextAlignment(.center)

            VStack(spacing: 2) {
                Text("BUILD YOUR EVERYDAY.")
                    .font(.app(.caption2, weight: .bold))
                    .tracking(1.0)
                    .foregroundColor(Color.AccentLimeText)

                Text("Your daily habits and routines.")
                    .font(.app(.caption))
                    .foregroundColor(Color.SubtitleText)

                Text("No servers, no tracking. Saved only on your device or private iCloud — inaccessible to the developer.")
                    .font(.app(.caption2))
                    .foregroundColor(Color.EvenLighterText)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                    .padding(.horizontal, 12)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.app(.caption2, weight: .bold))
                .tracking(0.8)
                .foregroundColor(Color.SubtitleText)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content()
            }
            .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private var divider: some View {
        Divider()
            .background(Color.Outline)
            .padding(.leading, 54)
    }

    private func iconBadge(_ systemImage: String, bg: Color) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 28, height: 28)
            .background(bg, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func settingsNavRow(
        route: SettingsRoute,
        icon: String,
        iconBg: Color,
        title: LocalizedStringKey,
        titleColor: Color = Color.PrimaryText,
        trailing: String?
    ) -> some View {
        NavigationLink(value: route) {
            rowBody(icon: icon, iconBg: iconBg, title: title, titleColor: titleColor, trailing: trailing)
        }
        .buttonStyle(.plain)
    }

    private func settingsButtonRow(
        icon: String,
        iconBg: Color,
        title: LocalizedStringKey,
        titleColor: Color = Color.PrimaryText,
        trailing: String?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            rowBody(icon: icon, iconBg: iconBg, title: title, titleColor: titleColor, trailing: trailing)
        }
        .buttonStyle(.plain)
    }

    private func rowBody(
        icon: String,
        iconBg: Color,
        title: LocalizedStringKey,
        titleColor: Color,
        trailing: String?
    ) -> some View {
        HStack(spacing: 12) {
            iconBadge(icon, bg: iconBg)
            Text(title)
                .font(.app(.subheadline, weight: .medium))
                .foregroundColor(titleColor)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.app(.subheadline))
                    .foregroundColor(Color.SubtitleText)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color.EvenLighterText)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    private func prepareExport() {
        do {
            let data = try store.exportBackupData()
            exportDocument = BackupDocument(data: data)
            showExporter = true
        } catch {
            Toasts.shared.showProblem(String(localized: "Export failed"))
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            try store.importBackupData(data)
        } catch {
            Toasts.shared.showProblem(String(localized: "Invalid backup file"))
        }
    }
}
