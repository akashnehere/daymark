import SwiftUI

struct SettingsEraseView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var showEraseAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSectionTitle("Danger Zone")

            Button {
                HapticsManager.notify(.warning)
                showEraseAlert = true
            } label: {
                Text("Permanently Delete Everything")
                    .font(.app(.body, weight: .semibold))
                    .foregroundColor(Color.AlertRed)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: .settingsRowHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .settingsSectionRows()

            SettingsSectionFooter("This permanently deletes all habits, schedules, completion logs, and local reminders on this device. Export a JSON backup first if you want to keep a copy.")
        }
        .settingsSubviewPage(title: "Erase Data")
        .alert("Erase All Data?", isPresented: $showEraseAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Erase Everything", role: .destructive) {
                store.eraseAllData()
                dismiss()
            }
        } message: {
            Text("All habits, schedules, completion history, and reminders will be permanently deleted from this iPhone. This action cannot be undone.")
        }
    }
}
