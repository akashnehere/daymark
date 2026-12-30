import DaymarkCore
import SwiftUI
import UIKit
@preconcurrency import UserNotifications
@preconcurrency import UserNotificationsUI

@objc(NotificationViewController)
@MainActor
final class NotificationViewController: UIViewController, UNNotificationContentExtension {
    private enum ActionIdentifier {
        static let logDefault = "daymark.action.log_default"
        static let recordCustom = "daymark.action.record_custom"
        static let markComplete = "daymark.action.mark_complete"
        static let skipToday = "daymark.action.skip_today"
    }

    private let model = NotificationHabitModel()
    private var hostingController: UIHostingController<NotificationHabitCardView>?

    override func viewDidLoad() {
        super.viewDidLoad()

        let rootView = NotificationHabitCardView(model: model) { [weak self] in
            self?.updatePreferredHeight()
        }
        let hosting = UIHostingController(rootView: rootView)
        hosting.view.backgroundColor = .clear
        hosting.view.translatesAutoresizingMaskIntoConstraints = false

        addChild(hosting)
        view.addSubview(hosting.view)
        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        hosting.didMove(toParent: self)
        hostingController = hosting
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updatePreferredHeight()
    }

    nonisolated func didReceive(_ notification: UNNotification) {
        MainActor.assumeIsolated {
            if let rawId = notification.request.content.userInfo["habitId"] as? String,
               let habitId = UUID(uuidString: rawId) {
                model.load(habitId: habitId)
            }
            updatePreferredHeight()
        }
    }

    nonisolated func didReceive(
        _ response: UNNotificationResponse,
        completionHandler completion: @escaping (UNNotificationContentExtensionResponseOption) -> Void
    ) {
        let option = MainActor.assumeIsolated {
            handleResponse(response)
        }
        completion(option)
    }

    private func handleResponse(_ response: UNNotificationResponse) -> UNNotificationContentExtensionResponseOption {
        switch response.actionIdentifier {
        case ActionIdentifier.logDefault:
            _ = model.perform(.addDefault)
            updatePreferredHeight()
            return .doNotDismiss

        case ActionIdentifier.recordCustom:
            if let textInput = response as? UNTextInputNotificationResponse,
               let parsed = HabitQuickRecorder.parsePositiveAmount(textInput.userText) {
                _ = model.perform(.addAmount(parsed))
                updatePreferredHeight()
            }
            return .doNotDismiss

        case ActionIdentifier.markComplete:
            _ = model.perform(.markComplete)
            return .dismiss

        case ActionIdentifier.skipToday:
            _ = model.perform(.skipToday)
            return .dismiss

        default:
            return .dismissAndForwardAction
        }
    }

    private func updatePreferredHeight() {
        guard let hosting = hostingController else { return }
        let targetWidth = view.bounds.width > 0 ? view.bounds.width : 360
        let size = hosting.sizeThatFits(in: CGSize(width: targetWidth, height: UIView.layoutFittingExpandedSize.height))
        let resolvedHeight = max(130, ceil(size.height))
        if abs(preferredContentSize.height - resolvedHeight) > 1 {
            preferredContentSize = CGSize(width: targetWidth, height: resolvedHeight)
        }
    }
}
