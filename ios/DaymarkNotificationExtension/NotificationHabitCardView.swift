import CoreFoundation
import DaymarkCore
import Observation
import SwiftUI
import WidgetKit

@Observable
@MainActor
final class NotificationHabitModel {
    private(set) var habit: Habit?
    private(set) var log: HabitLog?
    private(set) var feedbackMessage: String?
    private(set) var preferredColorScheme: ColorScheme? = .dark

    private var habitId: UUID?
    private let date = LocalDateKey()

    func load(habitId: UUID) {
        self.habitId = habitId
        let rawScheme = AppGroupConfig.sharedDefaults?.object(forKey: AppGroupConfig.DefaultsKey.colourScheme) as? Int ?? 2
        switch rawScheme {
        case 1: preferredColorScheme = .light
        case 0: preferredColorScheme = nil
        default: preferredColorScheme = .dark
        }

        guard let repo = try? HabitRepository(databaseURL: AppGroupConfig.databaseURL()),
              let snapshot = try? repo.fetchSnapshot() else {
            habit = nil
            log = nil
            return
        }
        habit = snapshot.habits.first(where: { $0.id == habitId })
        log = snapshot.logsByHabit[habitId]?[date]
    }

    @discardableResult
    func perform(_ action: HabitQuickRecordAction) -> HabitQuickRecordResult? {
        guard let habitId,
              let repo = try? HabitRepository(databaseURL: AppGroupConfig.databaseURL()),
              let result = try? HabitQuickRecorder.perform(
                  action,
                  habitId: habitId,
                  date: date,
                  repository: repo
              ) else {
            return nil
        }

        habit = result.habit
        log = result.log
        feedbackMessage = feedbackLabel(for: action, result: result)
        WidgetCenter.shared.reloadAllTimelines()
        notifyMainAppDatabaseChanged()
        return result
    }

    private func feedbackLabel(for action: HabitQuickRecordAction, result: HabitQuickRecordResult) -> String {
        let unitSuffix = result.habit.unit.isEmpty ? "" : " \(result.habit.unit)"
        switch action {
        case .markComplete:
            return String(localized: "Marked Completed")
        case .skipToday:
            return String(localized: "Skipped Today")
        case .resetToday:
            return String(localized: "Reset to 0")
        case .toggleCheckbox:
            return result.log.status == .completed
                ? String(localized: "Marked Completed")
                : String(localized: "Reset to 0")
        case .addDefault, .addAmount:
            if let delta = result.deltaApplied, delta > 0 {
                let deltaText = L10n.formatNumber(delta, maxFractionDigits: 2)
                return String(localized: "Recorded +\(deltaText)\(unitSuffix)")
            }
            let totalText = L10n.formatNumber(result.log.value, maxFractionDigits: 2)
            return String(localized: "Updated to \(totalText)\(unitSuffix)")
        }
    }

    private func notifyMainAppDatabaseChanged() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = CFNotificationName(AppGroupConfig.databaseChangedDarwinNotification as CFString)
        CFNotificationCenterPostNotification(center, name, nil, nil, true)
    }
}

struct NotificationHabitCardView: View {
    let model: NotificationHabitModel
    let onLayoutInvalidated: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var habit: Habit? { model.habit }
    private var log: HabitLog? { model.log }

    private var currentValue: Double {
        guard let log, log.status != .skipped else { return 0 }
        return log.value
    }

    private var progressRatio: Double {
        guard let habit, habit.targetValue > 0 else { return 0 }
        if log?.status == .completed { return 1.0 }
        return min(1.0, max(0, currentValue / habit.targetValue))
    }

    private var percentage: Int {
        Int((progressRatio * 100).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let habit {
                headerRow(for: habit)

                if habit.trackingType == .checkbox {
                    checkboxControls(for: habit)
                } else {
                    numericControls(for: habit)
                }

                if let feedback = model.feedbackMessage {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color.AccentLimeText)
                        Text(feedback)
                            .font(.app(.caption, weight: .semibold))
                            .foregroundColor(Color.SubtitleText)
                        Spacer()
                    }
                    .transition(.opacity)
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Color.SubtitleText)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Habit unavailable")
                            .font(.app(.subheadline, weight: .bold))
                            .foregroundColor(Color.PrimaryText)
                        Text("This habit could not be found in DayMark.")
                            .font(.app(.caption, weight: .medium))
                            .foregroundColor(Color.SubtitleText)
                    }
                    Spacer()
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.PrimaryBackground)
        .preferredColorScheme(model.preferredColorScheme)
        .onChange(of: model.log?.status) { _, _ in onLayoutInvalidated() }
        .onChange(of: model.feedbackMessage) { _, _ in onLayoutInvalidated() }
    }

    @ViewBuilder
    private func headerRow(for habit: Habit) -> some View {
        let habitColor = Color(hex: habit.colorHex)
        let isCompleted = log?.status == .completed
        let isSkipped = log?.status == .skipped

        HStack(spacing: 12) {
            Image(systemName: habit.symbolName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(habitColor)
                .frame(width: 38, height: 38)
                .background(
                    habitColor.opacity(0.20),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.app(.headline, weight: .bold))
                    .foregroundColor(Color.PrimaryText)
                    .lineLimit(1)

                Text(subtitleText(for: habit))
                    .font(.app(.caption, weight: .medium))
                    .foregroundColor(Color.SubtitleText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            ZStack {
                RingView(
                    percent: progressRatio,
                    lineWidth: 3.5,
                    activeColor: isCompleted ? Color.AccentLime : habitColor,
                    trackColor: Color.Outline
                )
                .frame(width: 36, height: 36)

                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color.AccentLimeText)
                } else if isSkipped {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color.WarningAmber)
                } else {
                    Text(L10n.formatPercent(percentage))
                        .font(.app(size: 9, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(Color.SubtitleText)
                }
            }
        }
    }

    @ViewBuilder
    private func checkboxControls(for habit: Habit) -> some View {
        let isCompleted = log?.status == .completed
        let isSkipped = log?.status == .skipped

        HStack(spacing: 10) {
            Button {
                performWithAnimation(.toggleCheckbox)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isCompleted ? "checkmark.circle.fill" : "checkmark")
                        .font(.system(size: 13, weight: .bold))
                    Text(isCompleted ? "Completed" : "Mark Completed")
                        .font(.app(.subheadline, weight: .bold))
                }
                .foregroundColor(isCompleted ? Color.AccentLimeInk : Color.PrimaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    isCompleted ? Color.AccentLime : Color.TertiaryBackground,
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(isCompleted ? Color.clear : Color.Outline, lineWidth: 1)
                }
            }
            .buttonStyle(.plain)

            Button {
                performWithAnimation(isSkipped ? .resetToday : .skipToday)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text(isSkipped ? "Skipped" : "Skip Today")
                        .font(.app(.subheadline, weight: .semibold))
                }
                .foregroundColor(isSkipped ? Color.PrimaryBackground : Color.SubtitleText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    isSkipped ? Color.WarningAmber : Color.TertiaryBackground,
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(isSkipped ? Color.clear : Color.Outline, lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func numericControls(for habit: Habit) -> some View {
        let unitSuffix = habit.unit.isEmpty ? "" : " \(habit.unit)"
        let defaultStep = habit.resolvedDefaultIncrement
        let isCompleted = log?.status == .completed
        let isSkipped = log?.status == .skipped

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(L10n.formatNumber(currentValue, maxFractionDigits: 2))
                        .font(.app(size: 28, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(Color.PrimaryText)
                        .contentTransition(.numericText(value: currentValue))

                    Text("/ \(L10n.formatNumber(habit.targetValue, maxFractionDigits: 2))\(unitSuffix)")
                        .font(.app(.subheadline, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(Color.SubtitleText)
                }

                Spacer()

                if isSkipped {
                    Text("Skipped")
                        .font(.app(.caption, weight: .bold))
                        .foregroundColor(Color.WarningAmber)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.WarningAmber.opacity(0.14), in: Capsule())
                } else {
                    Text(L10n.formatPercent(percentage))
                        .font(.app(.caption, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(isCompleted ? Color.AccentLimeText : Color.SubtitleText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.TertiaryBackground, in: Capsule())
                }
            }

            LinearProgressBar(
                percent: progressRatio,
                height: 6,
                activeColor: isCompleted ? Color.AccentLime : Color(hex: habit.colorHex),
                trackColor: Color.TertiaryBackground
            )

            HStack(spacing: 8) {
                Button {
                    performWithAnimation(.addAmount(-defaultStep))
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(currentValue > 0 ? Color.PrimaryText : Color.EvenLighterText)
                        .frame(width: 34, height: 34)
                        .background(Color.TertiaryBackground, in: Circle())
                        .overlay { Circle().stroke(Color.Outline, lineWidth: 1) }
                }
                .buttonStyle(.plain)
                .disabled(currentValue <= 0)
                .accessibilityLabel("Decrease")

                ForEach(habit.quickIncrementOptions, id: \.self) { delta in
                    let isDefault = abs(delta - defaultStep) < 0.0001
                    Button {
                        performWithAnimation(.addAmount(delta))
                    } label: {
                        Text("+\(L10n.formatNumber(delta, maxFractionDigits: 2))\(unitSuffix)")
                            .font(.app(.caption, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(isDefault ? Color.AccentLimeInk : Color.PrimaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                isDefault ? Color.AccentLime : Color.TertiaryBackground,
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(isDefault ? Color.clear : Color.Outline, lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Button {
                    performWithAnimation(.markComplete)
                } label: {
                    Label("Mark Complete", systemImage: "checkmark")
                        .font(.app(.caption, weight: .bold))
                        .foregroundColor(isCompleted ? Color.AccentLimeInk : Color.PrimaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            isCompleted ? Color.AccentLime : Color.TertiaryBackground,
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    performWithAnimation(.skipToday)
                } label: {
                    Label("Skip Today", systemImage: "forward.fill")
                        .font(.app(.caption, weight: .semibold))
                        .foregroundColor(isSkipped ? Color.PrimaryBackground : Color.SubtitleText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            isSkipped ? Color.WarningAmber : Color.TertiaryBackground,
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    performWithAnimation(.resetToday)
                } label: {
                    Text("Reset")
                        .font(.app(.caption, weight: .semibold))
                        .foregroundColor(Color.SubtitleText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func subtitleText(for habit: Habit) -> String {
        switch habit.trackingType {
        case .checkbox:
            return habit.unit.isEmpty
                ? String(localized: "Daily check-in")
                : habit.unit
        case .numeric, .duration:
            let target = L10n.formatNumber(habit.targetValue, maxFractionDigits: 2)
            let step = L10n.formatNumber(habit.resolvedDefaultIncrement, maxFractionDigits: 2)
            let unitSuffix = habit.unit.isEmpty ? "" : " \(habit.unit)"
            return String(localized: "Target: \(target)\(unitSuffix) · Default: +\(step)\(unitSuffix)")
        }
    }

    private func performWithAnimation(_ action: HabitQuickRecordAction) {
        if reduceMotion {
            _ = model.perform(action)
        } else {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                _ = model.perform(action)
            }
        }
    }
}
