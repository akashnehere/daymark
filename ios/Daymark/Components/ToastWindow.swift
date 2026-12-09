import Combine
import SwiftUI

struct ToastMessage: Equatable {
    let id: String
    let title: String
    let systemImage: String?
    let color: Color

    static func done(_ title: String, systemImage: String = "checkmark.circle.fill") -> ToastMessage {
        ToastMessage(id: "done.\(title)", title: title, systemImage: systemImage, color: Color.AccentLime)
    }

    static func problem(_ title: String, systemImage: String = "exclamationmark.triangle.fill") -> ToastMessage {
        ToastMessage(id: "problem.\(title)", title: title, systemImage: systemImage, color: Color.AlertRed)
    }
}

/// Centralized non-blocking top capsule toast manager inspired by `dimeApp/Components/Toolbar/Toast.swift`.
@MainActor
final class Toasts: ObservableObject {
    static let shared = Toasts()

    @Published private(set) var current: ToastMessage?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    func show(_ message: ToastMessage, duration: TimeInterval = 2.0) {
        hideWorkItem?.cancel()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            current = message
        }

        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.25)) {
                self?.current = nil
            }
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    func showDone(_ title: String) {
        show(.done(title))
    }

    func showProblem(_ title: String) {
        show(.problem(title))
    }
}

struct ToastWindowOverlay: View {
    @ObservedObject private var toasts = Toasts.shared

    var body: some View {
        VStack {
            if let message = toasts.current {
                HStack(spacing: 8) {
                    if let systemImage = message.systemImage {
                        Image(systemName: systemImage)
                            .font(.app(.subheadline, weight: .semibold))
                            .foregroundColor(message.color)
                    } else {
                        ProgressView()
                            .controlSize(.small)
                    }

                    Text(message.title)
                        .font(.app(.subheadline, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.SecondaryBackground)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.Outline, lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer()
        }
        .padding(.top, 8)
        .padding(.horizontal, 16)
        .allowsHitTesting(false)
    }
}
