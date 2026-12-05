import SwiftUI

/// Level-up: the simulation is paused while three cards are shown.
struct UpgradeOverlay: View {
    @ObservedObject var session: GameSession
    let options: [UpgradeOption]
    @State private var appeared = false

    var body: some View {
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("LEVEL UP!")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: Color(red: 0.2, green: 0.7, blue: 0.35), radius: 0, x: 3, y: 3)
                Text("Choose an upgrade")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.ink.opacity(0.7))

                ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                    Button { session.choose(option) } label: { card(option) }
                        .buttonStyle(.plain)
                        .scaleEffect(appeared ? 1 : 0.7)
                        .opacity(appeared ? 1 : 0)
                        .animation(.spring(duration: 0.35, bounce: 0.4).delay(Double(index) * 0.06), value: appeared)
                }

                if session.adsAvailable {
                    Button(action: session.rerollWithAd) {
                        Label(session.isShowingAd ? "Playing ad…" : "Reroll (watch ad)", systemImage: "play.rectangle.fill")
                    }
                    .buttonStyle(BlockButtonStyle(color: Theme.lavender))
                    .disabled(!session.rerollAvailable || session.isShowingAd)
                    .opacity(session.rerollAvailable ? 1 : 0.4)
                    .padding(.top, 6)
                }
            }
            .padding(24)
        }
        .onAppear { appeared = true }
        .onChange(of: options) { _, _ in
            appeared = false
            withAnimation { appeared = true }
        }
    }

    private func card(_ option: UpgradeOption) -> some View {
        let color = Theme.rarity(option.rarity)
        return HStack(spacing: 14) {
            Image(systemName: option.symbolName)
                .font(.system(size: 28, weight: .bold))
                .frame(width: 56, height: 56)
                .background(color.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(option.title).font(.system(.headline, design: .rounded).weight(.heavy))
                    Spacer()
                    if option.isNew {
                        Text("NEW").font(.caption2.weight(.black))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.gold, in: Capsule()).foregroundStyle(Theme.ink)
                    } else if option.kind != .heal {
                        Text("LV \(option.nextLevel)").font(.caption.weight(.heavy)).foregroundStyle(color)
                    }
                }
                Text(option.detail)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Theme.ink.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
                Text(option.rarity.displayName.uppercased())
                    .font(.caption2.weight(.black))
                    .foregroundStyle(color)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(color, lineWidth: 2))
    }
}
