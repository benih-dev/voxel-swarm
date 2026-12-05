import SwiftUI

struct GameOverView: View {
    @ObservedObject var session: GameSession
    let victory: Bool
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()
            Panel {
                VStack(spacing: 18) {
                    Text(victory ? "VICTORY!" : "GAME OVER")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundStyle(victory ? Theme.gold : Theme.hp)
                    HStack(spacing: 22) {
                        stat("Time", formatTime(session.seconds), "clock.fill")
                        stat("Kills", "\(session.kills)", "scope")
                        stat("Level", "\(session.level)", "sparkle")
                    }
                    VStack(spacing: 4) {
                        Text("Gold earned").font(.caption.weight(.bold)).foregroundStyle(.white.opacity(0.6))
                        GoldLabel(amount: session.goldEarned)
                            .font(.system(size: 30, weight: .black, design: .rounded))
                            .scaleEffect(session.goldDoubled ? 1.15 : 1)
                            .animation(.spring(duration: 0.4, bounce: 0.5), value: session.goldDoubled)
                    }
                    if !session.goldDoubled {
                        Button(action: session.doubleGoldWithAd) {
                            Label(session.isShowingAd ? "Playing ad…" : "Double gold (watch ad)", systemImage: "play.rectangle.fill")
                        }
                        .buttonStyle(BlockButtonStyle(color: Theme.gold.opacity(0.85)))
                        .disabled(session.isShowingAd)
                    }
                    Button("Back to lobby", action: onContinue)
                        .buttonStyle(BlockButtonStyle())
                        .disabled(session.isShowingAd)
                }
                .foregroundStyle(.white)
            }
            .padding(24)
        }
    }

    private func stat(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(Theme.accent)
            Text(value).font(.system(.title3, design: .rounded).weight(.heavy)).monospacedDigit()
            Text(title).font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.6))
        }
    }
}
