import DaymarkCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsBackupsView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.locale) private var locale
    @State private var syncManager = DataSyncManager.shared
    @State private var showFolderPicker = false
    @State private var entryToRestore: AutoBackupEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 0) {
                SettingsSectionTitle("Backup Status")

                VStack(spacing: 0) {
                    HStack {
                        Text("Sync Mode")
                            .font(.app(.body, weight: .medium))
                            .foregroundColor(Color.PrimaryText)
                        Spacer()
                        Text(SyncConfiguration.isCloudKitEnabled ? "iCloud (CloudKit)" : "Local + Folder")
                            .font(.app(.subheadline, weight: .semibold))
                            .foregroundColor(Color.SubtitleText)
                    }
                    .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)

                    Divider().background(Color.Outline)

                    HStack {
                        Text("Last Snapshot")
                            .font(.app(.body, weight: .medium))
                            .foregroundColor(Color.PrimaryText)
                        Spacer()
                        Text(lastBackupLabel)
                            .font(.app(.subheadline))
                            .foregroundColor(statusTint)
                    }
                    .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)

                    Divider().background(Color.Outline)

                    Button {
                        Task {
                            await store.triggerBackupNow()
                            Toasts.shared.showDone(String(localized: "Backup saved"))
                        }
                    } label: {
                        HStack {
                            Text(syncManager.syncState == .syncing ? "Backing Up..." : "Back Up Now")
                                .font(.app(.body, weight: .medium))
                                .foregroundColor(Color.AccentLimeText)
                            Spacer()
                            if syncManager.syncState == .syncing {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .foregroundColor(Color.AccentLimeText)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(syncManager.syncState == .syncing)
                }
                .settingsSectionRows()

                SettingsSectionFooter(verbatim: statusFooterText)
            }

            VStack(alignment: .leading, spacing: 0) {
                SettingsSectionTitle("iCloud Drive / Files Sync Folder")

                VStack(spacing: 0) {
                    if let folderName = syncManager.mirrorFolderName {
                        HStack {
                            Text("Linked Folder")
                                .font(.app(.body, weight: .medium))
                                .foregroundColor(Color.PrimaryText)
                            Spacer()
                            Text(folderName)
                                .font(.app(.subheadline, weight: .semibold))
                                .foregroundColor(Color.AccentLimeText)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)

                        Divider().background(Color.Outline)

                        Button {
                            showFolderPicker = true
                        } label: {
                            HStack {
                                Text("Change Folder")
                                    .font(.app(.body, weight: .medium))
                                    .foregroundColor(Color.PrimaryText)
                                Spacer()
                                Image(systemName: "folder")
                                    .foregroundColor(Color.SubtitleText)
                            }
                            .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Divider().background(Color.Outline)

                        Button {
                            syncManager.unlinkMirrorFolder()
                            Toasts.shared.showDone(String(localized: "Folder unlinked"))
                        } label: {
                            HStack {
                                Text("Unlink Folder")
                                    .font(.app(.body, weight: .medium))
                                    .foregroundColor(Color.AlertRed)
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            showFolderPicker = true
                        } label: {
                            HStack {
                                Text("Link iCloud Drive Folder")
                                    .font(.app(.body, weight: .medium))
                                    .foregroundColor(Color.AccentLimeText)
                                Spacer()
                                Image(systemName: "icloud.and.arrow.up")
                                    .foregroundColor(Color.AccentLimeText)
                            }
                            .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .settingsSectionRows()

                SettingsSectionFooter("Pick any folder in Files (such as iCloud Drive/Daymark) to mirror your latest JSON backup automatically whenever your habits change.")
            }

            VStack(alignment: .leading, spacing: 0) {
                SettingsSectionTitle(verbatim: String(localized: "Automatic Snapshots (\(syncManager.backups.count))"))

                if syncManager.backups.isEmpty {
                    Text("No automatic snapshots saved yet. Snapshots are created automatically after you log or edit habits.")
                        .font(.app(.subheadline))
                        .foregroundColor(Color.SubtitleText)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSectionRows()
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(syncManager.backups.enumerated()), id: \.element.id) { idx, entry in
                            Button {
                                entryToRestore = entry
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(L10n.abbreviatedDateTime(entry.createdAt, locale: locale))
                                            .font(.app(.body, weight: .medium))
                                            .foregroundColor(Color.PrimaryText)
                                        Text(syncManager.formattedSummary(for: entry))
                                            .font(.app(.caption))
                                            .monospacedDigit()
                                            .foregroundColor(Color.SubtitleText)
                                    }
                                    Spacer()
                                    Text("Restore")
                                        .font(.app(.caption, weight: .bold))
                                        .foregroundColor(Color.AccentLimeText)
                                }
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .overlay(alignment: .bottom) {
                                if idx < syncManager.backups.count - 1 {
                                    Divider().background(Color.Outline)
                                }
                            }
                        }
                    }
                    .settingsSectionRows()
                }
            }
        }
        .settingsSubviewPage(title: "Auto-Backup & Sync")
        .onAppear {
            syncManager.refreshBackups()
        }
        .fileImporter(isPresented: $showFolderPicker, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url):
                do {
                    try syncManager.linkMirrorFolder(url: url)
                    Task {
                        await store.triggerBackupNow()
                        Toasts.shared.showDone(String(localized: "Sync folder linked"))
                    }
                } catch {
                    Toasts.shared.showProblem(String(localized: "Could not link folder"))
                }
            case .failure:
                break
            }
        }
        .alert(
            "Restore Snapshot?",
            isPresented: Binding(
                get: { entryToRestore != nil },
                set: { if !$0 { entryToRestore = nil } }
            )
        ) {
            Button("Cancel", role: .cancel) {
                entryToRestore = nil
            }
            Button("Restore", role: .destructive) {
                guard let entry = entryToRestore else { return }
                entryToRestore = nil
                do {
                    let data = try Data(contentsOf: entry.url)
                    try store.importBackupData(data)
                } catch {
                    Toasts.shared.showProblem(String(localized: "Could not restore snapshot"))
                }
            }
        } message: {
            if let entry = entryToRestore {
                Text("This replaces current habits and history with the snapshot from \(L10n.abbreviatedDateTime(entry.createdAt, locale: locale)).")
            }
        }
    }

    private var lastBackupLabel: String {
        if let date = syncManager.lastBackupDate {
            return L10n.relativeDate(date, locale: locale)
        }
        return String(localized: "None yet")
    }

    private var statusTint: Color {
        switch syncManager.syncState {
        case .problem: return Color.AlertRed
        case .synced: return Color.AccentLimeText
        default: return Color.SubtitleText
        }
    }

    private var statusFooterText: String {
        if case .problem(let message) = syncManager.syncState {
            return String(localized: "Last sync error: \(message)")
        }
        if SyncConfiguration.isCloudKitEnabled {
            return String(localized: "Saved only on your device or private iCloud — never on developer servers.")
        }
        return String(localized: "DayMark keeps your last \(SyncConfiguration.maxRetainedAutoBackups) local JSON snapshots on your device — zero server storage.")
    }
}
