import SwiftUI

struct HUDView: View {
    @ObservedObject var session: GameSession

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    bar(value: Double(session.hp / max(session.maxHP, 1)), color: Theme.hp,
                        label: "\(Int(session.hp.rounded(.up)))/\(Int(session.maxHP))", icon: "heart.fill")
                    bar(value: session.xpProgress, color: Theme.xp, label: "LV \(session.level)", icon: "sparkle")
                }
                VStack(spacing: 2) {
                    Text(formatTime(session.seconds))
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                    Label("\(session.kills)", systemImage: "scope")
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink.opacity(0.75))
                }
                .frame(width: 76)
                .padding(.vertical, 4)
                .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 10))
                Button(action: session.pause) {
                    Image(systemName: "pause.fill")
                        .font(.title3.weight(.bold))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 10))
                }
                .foregroundStyle(Theme.ink)
            }

            HStack(spacing: 6) {
                ForEach(session.loadout) { item in
                    HStack(spacing: 3) {
                        Image(systemName: item.symbolName)
                        Text("\(item.currentLevel)").monospacedDigit()
                    }
                    .font(.system(.caption2, design: .rounded).weight(.heavy))
                    .padding(.horizontal, 7).padding(.vertical, 4)
                    .background(.white.opacity(0.85), in: Capsule())
                }
                Spacer()
            }

            if let boss = session.bossHealth, let name = session.bossName {
                VStack(spacing: 3) {
                    Text(name).font(.system(.caption, design: .rounded).weight(.black)).foregroundStyle(Theme.hp)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.7))
                            Capsule().fill(Theme.hp).frame(width: geo.size.width * CGFloat(boss))
                        }
                    }
                    .frame(height: 10)
                }
                .padding(.horizontal, 30)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if let banner = session.banner {
                Text(banner)
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.hp, radius: 0, x: 3, y: 3)
                    .padding(.top, 40)
                    .transition(.scale.combined(with: .opacity))
            }
            Spacer()
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .animation(.spring(duration: 0.3), value: session.banner)
        .animation(.easeInOut, value: session.bossName)
    }

    private func bar(value: Double, color: Color, label: String, icon: String) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.75))
                RoundedRectangle(cornerRadius: 5).fill(color)
                    .frame(width: max(0, geo.size.width * CGFloat(min(max(value, 0), 1))))
                    .animation(.easeOut(duration: 0.15), value: value)
                HStack(spacing: 4) {
                    Image(systemName: icon)
                    Text(label).monospacedDigit()
                }
                .font(.system(.caption, design: .rounded).weight(.heavy))
                .padding(.horizontal, 6)
                .foregroundStyle(Theme.ink)
            }
        }
        .frame(height: 20)
    }
}
