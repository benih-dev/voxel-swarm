import SwiftUI

struct ReviveOverlay: View {
    @ObservedObject var session: GameSession
    @State private var countdown = 8
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            Panel {
                VStack(spacing: 16) {
                    Text("YOU SHATTERED")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.hp)
                    Text("Watch an ad to revive with 60% HP and a shockwave that clears nearby enemies.")
                        .multilineTextAlignment(.center)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(Theme.ink.opacity(0.8))
                    Text("\(countdown)")
                        .font(.system(size: 54, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    Button(action: session.reviveWithAd) {
                        Label(session.isShowingAd ? "Playing ad…" : "Revive", systemImage: "play.rectangle.fill")
                    }
                    .buttonStyle(BlockButtonStyle(color: Color(red: 0.25, green: 0.8, blue: 0.4)))
                    .disabled(session.isShowingAd)
                    Button("No thanks", action: session.declineRevive)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(Theme.ink.opacity(0.6))
                        .disabled(session.isShowingAd)
                }
            }
            .padding(28)
        }
        .onReceive(timer) { _ in
            guard !session.isShowingAd else { return }
            countdown -= 1
            if countdown <= 0 { session.declineRevive() }
        }
    }
}
