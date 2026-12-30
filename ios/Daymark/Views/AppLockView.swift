import SwiftUI

struct AppLockView: View {
    let biometryLabel: String
    let isFaceID: Bool
    let errorMessage: String?
    let onUnlock: () -> Void

    var body: some View {
        ZStack {
            Color.PrimaryBackground.ignoresSafeArea()

            VStack(spacing: 22) {
                Spacer()

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 46))
                    .foregroundColor(Color.AccentLime)
                    .frame(width: 84, height: 84)
                    .background(Color.AccentLime.opacity(0.14), in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack(spacing: 6) {
                    Text("DayMark.")
                        .font(.app(.title, weight: .bold))
                        .foregroundColor(Color.PrimaryText)

                    Text("Locked to protect your local habit log.")
                        .font(.app(.subheadline))
                        .foregroundColor(Color.SubtitleText)
                        .multilineTextAlignment(.center)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.app(.caption, weight: .medium))
                        .foregroundColor(Color.AlertRed)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                Spacer()

                Button(action: onUnlock) {
                    HStack(spacing: 8) {
                        Image(systemName: isFaceID ? "faceid" : "lock.open.fill")
                        Text("Unlock with \(biometryLabel)")
                    }
                    .font(.app(.headline, weight: .bold))
                    .foregroundColor(Color.AccentLimeInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.AccentLime, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 28)
                .padding(.bottom, 32)
            }
        }
    }
}
