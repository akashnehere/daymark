import DaymarkCore
import SwiftUI
import UIKit
import UserNotifications

struct SettingsNotificationsView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @ObservedObject private var scheduler = ReminderScheduler.shared

    private var activeReminders: [(habit: Habit, reminder: Reminder)] {
        store.snapshot.habits.compactMap { habit in
            guard habit.status == .active,
                  let rem = store.snapshot.remindersByHabit[habit.id],
                  rem.enabled else {
                return nil
            }
            return (habit, rem)
        }
    }

    private var plannedNotificationCount: Int {
        let items: [(Habit, HabitSchedule, Reminder)] = activeReminders.map { pair in
            let schedule = store.snapshot.schedulesByHabit[pair.habit.id] ?? HabitSchedule(habitId: pair.habit.id)
            return (pair.habit, schedule, pair.reminder)
        }
        return ReminderTriggerPlanner.planTriggers(for: items).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 0) {
                SettingsSectionTitle("Permission Status")

                VStack(spacing: 0) {
                    HStack {
                        Text("iOS Notifications")
                            .font(.app(.body, weight: .medium))
                            .foregroundColor(Color.PrimaryText)
                        Spacer()
                        Text(statusLabel)
                            .font(.app(.subheadline, weight: .semibold))
                            .foregroundColor(statusColor)
                    }
                    .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)

                    Divider().background(Color.Outline)

                    if scheduler.authorizationStatus == .denied {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        } label: {
                            HStack {
                                Text("Open iOS Settings")
                                    .font(.app(.body, weight: .medium))
                                    .foregroundColor(Color.AccentLimeText)
                                Spacer()
                                Image(systemName: "arrow.up.forward.app")
                                    .foregroundColor(Color.AccentLimeText)
                            }
                            .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            Task {
                                await store.syncReminders()
                                Toasts.shared.showDone(String(localized: "Reminders synced"))
                            }
                        } label: {
                            HStack {
                                Text("Resync All Reminders")
                                    .font(.app(.body, weight: .medium))
                                    .foregroundColor(Color.AccentLimeText)
                                Spacer()
                                Image(systemName: "arrow.clockwise")
                                    .foregroundColor(Color.AccentLimeText)
                            }
                            .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .settingsSectionRows()

                SettingsSectionFooter("Reminders run locally on your iPhone using UNUserNotificationCenter with no server required.")
            }

            VStack(alignment: .leading, spacing: 0) {
                SettingsSectionTitle(verbatim: String(localized: "Scheduled Reminders (\(activeReminders.count))"))

                if activeReminders.isEmpty {
                    Text("No active reminders configured. Edit any habit to enable daily or repeating interval reminders.")
                        .font(.app(.subheadline))
                        .foregroundColor(Color.SubtitleText)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .settingsSectionRows()
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(activeReminders.enumerated()), id: \.element.habit.id) { idx, pair in
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(Color(hex: pair.habit.colorHex))
                                    .frame(width: 9, height: 9)

                                Text(pair.habit.name)
                                    .font(.app(.body, weight: .medium))
                                    .foregroundColor(Color.PrimaryText)
                                    .lineLimit(1)

                                Spacer()

                                Text(reminderSummary(pair.reminder))
                                    .font(.app(.subheadline))
                                    .monospacedDigit()
                                    .foregroundColor(Color.SubtitleText)
                            }
                            .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                            .overlay(alignment: .bottom) {
                                if idx < activeReminders.count - 1 {
                                    Divider().background(Color.Outline)
                                }
                            }
                        }
                    }
                    .settingsSectionRows()
                }

                SettingsSectionFooter(
                    "Using \(plannedNotificationCount) of \(ReminderTriggerPlanner.defaultMaxPendingSlots) local iOS reminder slots across active habits."
                )
            }
        }
        .settingsSubviewPage(title: "Notifications")
        .task {
            await scheduler.refreshAuthorizationStatus()
        }
    }

    private var statusLabel: String {
        switch scheduler.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return String(localized: "Allowed")
        case .denied: return String(localized: "Denied")
        case .notDetermined: return String(localized: "Not Requested")
        @unknown default: return String(localized: "Unknown")
        }
    }

    private var statusColor: Color {
        switch scheduler.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return Color.AccentLimeText
        case .denied: return Color.AlertRed
        default: return Color.SubtitleText
        }
    }

    private func reminderSummary(_ reminder: Reminder) -> String {
        switch reminder.mode {
        case .fixedTime:
            return reminder.reminderTime ?? "08:00"
        case .interval:
            let intervalText = L10n.formatInterval(minutes: reminder.resolvedIntervalMinutes)
            let start = reminder.windowStart ?? "08:00"
            let end = reminder.windowEnd ?? "20:00"
            return String(localized: "Every \(intervalText) · \(start)–\(end)")
        }
    }
}
