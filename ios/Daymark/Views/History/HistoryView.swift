import DaymarkCore
import SwiftUI

struct HistoryView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var scrollToTopTrigger: Int = 0
    var onOpenCatalog: () -> Void

    @State private var selectedDate: LocalDateKey = LocalDateKey()
    @State private var selectedMonthOffset: Int = 0
    @State private var stepperItem: TodayHabitItem?

    private var displayedMonthDate: Date {
        let cal = Calendar.current
        let base = store.todayKey.startOfDay(in: cal)
        return cal.date(byAdding: .month, value: selectedMonthOffset, to: base) ?? base
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: displayedMonthDate)
    }

    private var monthDates: [LocalDateKey?] {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: displayedMonthDate)
        guard let firstOfMonth = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }

        let firstKey = LocalDateKey(date: firstOfMonth, calendar: cal)
        let leadingBlanks = (firstKey.foundationWeekday - store.firstWeekday + 7) % 7

        var cells: [LocalDateKey?] = Array(repeating: nil, count: leadingBlanks)
        for day in range {
            if let key = LocalDateKey(year: comps.year ?? 2026, month: comps.month ?? 1, day: day) {
                cells.append(key)
            }
        }
        return cells
    }

    private var weekdayHeaders: [String] {
        let base = ["S", "M", "T", "W", "T", "F", "S"]
        let shift = max(0, store.firstWeekday - 1)
        return Array(base[shift...] + base[..<shift])
    }

    private var daySummary: DailyDashboardSummary {
        store.summary(for: selectedDate)
    }

    private var selectedDateTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, d MMM"
        let base = formatter.string(from: selectedDate.startOfDay()).uppercased()
        if daySummary.scheduledCount == 0 {
            return base
        }
        return "\(base) · \(daySummary.completedCount)/\(daySummary.scheduledCount) (\(daySummary.percentageInt)%)"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ScrollTopAnchor()

                VStack(alignment: .leading, spacing: 18) {
                    headerRow
                    calendarCard
                    dayLogSection
                    if !goalsOnSelectedDate.isEmpty {
                        dayGoalsSection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
            }
        }
        .background(Color.PrimaryBackground.ignoresSafeArea())
        .tabBarClearance()
        .scrollToTop(trigger: scrollToTopTrigger)
        .sheet(item: $stepperItem) { item in
            NumericStepperSheet(
                habit: item.habit,
                date: selectedDate,
                initialValue: item.currentValue
            ) { newValue, status in
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                    store.updateProgress(
                        habitId: item.habit.id,
                        on: selectedDate,
                        value: newValue,
                        status: status
                    )
                }
            }
            .presentationDetents([.height(360)])
            .presentationDragIndicator(.visible)
        }
    }

    private var headerRow: some View {
        HStack {
            Text("History.")
                .font(.app(.largeTitle, weight: .bold))
                .foregroundColor(Color.PrimaryText)

            Spacer()

            Button {
                HapticsManager.impact(.light)
                onOpenCatalog()
            } label: {
                Text("Habits")
                    .font(.app(.subheadline, weight: .semibold))
                    .foregroundColor(Color.PrimaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.TertiaryBackground, in: Capsule())
                    .overlay {
                        Capsule().stroke(Color.Outline, lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
        }
    }

    private var calendarCard: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        return VStack(spacing: 12) {
            HStack {
                Text(monthTitle)
                    .font(.app(.headline, weight: .bold))
                    .foregroundColor(Color.PrimaryText)

                Spacer()

                HStack(spacing: 14) {
                    Button {
                        if reduceMotion {
                            selectedMonthOffset -= 1
                        } else {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                selectedMonthOffset -= 1
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color.SubtitleText)
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Previous month")
                    Button {
                        if selectedMonthOffset < 0 {
                            if reduceMotion {
                                selectedMonthOffset += 1
                            } else {
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                    selectedMonthOffset += 1
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(selectedMonthOffset < 0 ? Color.SubtitleText : Color.EvenLighterText.opacity(0.4))
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .disabled(selectedMonthOffset >= 0)
                    .accessibilityLabel("Next month")
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { _, label in
                    Text(label)
                        .font(.app(.caption2, weight: .bold))
                        .foregroundColor(Color.EvenLighterText)
                }

                ForEach(Array(monthDates.enumerated()), id: \.offset) { _, dateOpt in
                    if let key = dateOpt {
                        dayCell(for: key)
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
        }
        .padding(16)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.Outline, lineWidth: 1)
        }
    }

    private func dayCell(for key: LocalDateKey) -> some View {
        let isFuture = key > store.todayKey
        let isSelected = key == selectedDate
        let summary = isFuture ? nil : store.summary(for: key)
        let dotColor: Color = {
            guard let summary, summary.scheduledCount > 0 else { return .clear }
            if summary.completedCount == summary.scheduledCount { return Color.AccentLime }
            if summary.completedCount > 0 { return Color.WarningAmber }
            return .clear
        }()

        return Button {
            guard !isFuture else { return }
            HapticsManager.impact(.light)
            if reduceMotion {
                selectedDate = key
            } else {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                    selectedDate = key
                }
            }
        } label: {
            VStack(spacing: 3) {
                Text("\(key.day)")
                    .font(.app(.caption, weight: isSelected ? .bold : .semibold))
                    .monospacedDigit()
                    .foregroundColor(
                        isFuture ? Color.EvenLighterText.opacity(0.4) : (isSelected ? Color.AccentLimeInk : Color.PrimaryText)
                    )
                    .frame(width: 28, height: 28)
                    .background {
                        Circle()
                            .fill(Color.AccentLime)
                            .scaleEffect(isSelected ? 1 : 0.6)
                            .opacity(isSelected ? 1 : 0)
                    }

                Circle()
                    .fill(dotColor)
                    .frame(width: 4, height: 4)
                    .scaleEffect(dotColor == .clear ? 0.5 : 1)
            }
            .frame(height: 36)
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.80), value: isSelected)
            .animation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.82), value: dotColor)
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel(key.startOfDay().formatted(date: .abbreviated, time: .omitted))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var dayLogSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(selectedDateTitle)
                .font(.app(.caption2, weight: .bold))
                .tracking(0.8)
                .foregroundColor(Color.SubtitleText)

            if daySummary.items.isEmpty {
                Text("No habits scheduled on this date.")
                    .font(.app(.subheadline))
                    .foregroundColor(Color.SubtitleText)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ForEach(daySummary.items) { item in
                    Button {
                        if item.habit.trackingType == .checkbox {
                            if reduceMotion {
                                store.toggleCheckbox(habitId: item.habit.id, on: selectedDate)
                            } else {
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                    store.toggleCheckbox(habitId: item.habit.id, on: selectedDate)
                                }
                            }
                        } else {
                            HapticsManager.impact(.light)
                            stepperItem = item
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.habit.symbolName)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Color(hex: item.habit.colorHex))
                                .frame(width: 32, height: 32)
                                .background(
                                    Color(hex: item.habit.colorHex).opacity(0.20),
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                )

                            Text(item.habit.name)
                                .font(.app(.subheadline, weight: .semibold))
                                .foregroundColor(Color.PrimaryText)

                            Spacer()

                            if item.habit.trackingType == .checkbox {
                                CheckpointView(
                                    isCompleted: item.isCompleted,
                                    size: 24,
                                    strokeWidth: 1.8,
                                    checkmarkSize: 11
                                )
                            } else {
                                Text("\(NumericStepperSheet.formatNumber(item.currentValue))/\(NumericStepperSheet.formatNumber(item.habit.targetValue))\(item.habit.unit)")
                                    .font(.app(.caption, weight: .bold))
                                    .monospacedDigit()
                                    .contentTransition(.numericText(value: item.currentValue))
                                    .foregroundColor(Color.AccentLimeText)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.AccentLime.opacity(0.16), in: Capsule())
                            }
                        }
                        .padding(13)
                        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.Outline, lineWidth: 1)
                        }
                        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82), value: item.isCompleted)
                        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82), value: item.currentValue)
                    }
                    .buttonStyle(HabitRowButtonStyle())
                }
            }
        }
    }

    private var goalsOnSelectedDate: [Goal] {
        store.snapshot.goals.filter {
            $0.status != .archived && $0.startDate <= selectedDate && selectedDate <= $0.endDate
        }
    }

    private var dayGoalsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("GOALS ON THIS DATE")
                .font(.app(.caption2, weight: .bold))
                .tracking(0.8)
                .foregroundColor(Color.SubtitleText)

            ForEach(goalsOnSelectedDate) { goal in
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        Image(systemName: goal.symbolName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color(hex: goal.colorHex))
                            .frame(width: 32, height: 32)
                            .background(
                                Color(hex: goal.colorHex).opacity(0.20),
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(goal.name)
                                .font(.app(.subheadline, weight: .semibold))
                                .foregroundColor(Color.PrimaryText)
                            Text("\(goal.startDate.startOfDay().formatted(date: .abbreviated, time: .omitted)) – \(goal.endDate.startOfDay().formatted(date: .abbreviated, time: .omitted))")
                                .font(.app(.caption))
                                .foregroundColor(Color.SubtitleText)
                        }

                        Spacer()

                        Text("\(goal.progressPercent(on: selectedDate))%")
                            .font(.app(.caption, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(Color.AccentLimeText)
                    }

                    LinearProgressBar(percent: goal.progressRatio(on: selectedDate))
                }
                .padding(13)
                .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.Outline, lineWidth: 1)
                }
            }
        }
    }
}
