import SwiftUI
import WidgetKit

@main
struct DaymarkWidgetsBundle: WidgetBundle {
    var body: some Widget {
        LockSummaryWidget()
        TodayHabitsWidget()
        WeeklyOverviewWidget()
        GoalCountdownWidget()
        GoalLockScreenWidget()
        if #available(iOS 18.0, *) {
            QuickCheckInControl()
        }
    }
}
