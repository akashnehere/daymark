import AppIntents
import SwiftUI
import WidgetKit

@available(iOS 18.0, *)
struct QuickCheckInControl: ControlWidget {
    static let kind = "QuickCheckInControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenTodayIntent()) {
                Label("DayMark", systemImage: "checkmark.circle.fill")
            }
        }
        .displayName("Quick Check-In")
        .description("Open DayMark Today from Control Center, Lock Screen, or Action Button.")
    }
}
