import SwiftUI

struct LobbyView: View {
    @EnvironmentObject private var profile: ProfileStore
    let store: PurchaseService
    let onPlay: () -> Void
    @State private var showShop = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.08, green: 0.1, blue: 0.2), Color(red: 0.15, green: 0.08, blue: 0.22)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    header
                    title
                    characters
                    metaUpgrades
                    Button(action: onPlay) {
                        Label("PLAY", systemImage: "play.fill").font(.system(size: 24, weight: .black, design: .rounded))
                    }
                    .buttonStyle(BlockButtonStyle(color: Color(red: 0.25, green: 0.8, blue: 0.4)))
                    .padding(.top, 4)
                    if profile.profile.runsPlayed > 0 {
                        Text("Best: \(formatTime(Int(profile.profile.bestTime)))  •  \(profile.profile.bestKills) kills")
                            .font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                .padding(20)
            }
        }
        .foregroundStyle(.white)
        .sheet(isPresented: $showShop) {
            ShopView(store: store).environmentObject(profile)
        }
    }

    private var header: some View {
        HStack {
            GoldLabel(amount: profile.profile.gold)
            Label("\(profile.profile.gems)", systemImage: "diamond.fill")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(Color(red: 0.75, green: 0.45, blue: 1))
                .monospacedDigit()
            Spacer()
            Button { showShop = true } label: {
                Label("Shop", systemImage: "cart.fill")
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Theme.gold, in: Capsule())
                    .foregroundStyle(.black)
            }
        }
    }

    private var title: some View {
        VStack(spacing: 2) {
            Text("VOXEL")
                .font(.system(size: 52, weight: .black, design: .rounded))
                .foregroundStyle(Theme.accent)
            Text("SWARM")
                .font(.system(size: 52, weight: .black, design: .rounded))
                .foregroundStyle(Theme.hp)
                .offset(y: -14)
            Text("Survive 5 minutes. Beat the Titan.")
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))
                .offset(y: -10)
        }
        .shadow(color: .black.opacity(0.5), radius: 0, x: 4, y: 4)
    }

    private var characters: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                Text("CHARACTER").font(.caption.weight(.black)).foregroundStyle(.white.opacity(0.6))
                HStack(spacing: 10) {
                    ForEach(CharacterKind.allCases, id: \.self) { character in
                        characterCard(character)
                    }
                }
            }
        }
    }

    private func characterCard(_ c: CharacterKind) -> some View {
        let unlocked = profile.isUnlocked(c)
        let selected = profile.profile.selectedCharacter == c
        return Button {
            if unlocked { profile.select(c) } else { profile.unlockWithGold(c) }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Theme.character(c)).frame(width: 40, height: 34)
                    RoundedRectangle(cornerRadius: 3).fill(Color(red: 0.6, green: 1, blue: 1)).frame(width: 28, height: 8)
                    if !unlocked {
                        Image(systemName: "lock.fill").font(.title3.weight(.bold)).foregroundStyle(.white)
                    }
                }
                Text(c.displayName).font(.system(.subheadline, design: .rounded).weight(.heavy))
                Image(systemName: c.startingWeapon.symbolName).font(.caption)
                if unlocked {
                    Text(c.tagline).font(.system(size: 10, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.65))
                        .lineLimit(2).frame(height: 26)
                } else if let cost = c.unlockCost {
                    GoldLabel(amount: cost).font(.caption.weight(.bold))
                        .opacity(profile.profile.gold >= cost ? 1 : 0.5)
                        .frame(height: 26)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(selected ? Theme.character(c).opacity(0.25) : Color.white.opacity(0.04),
                        in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? Theme.character(c) : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    private var metaUpgrades: some View {
        Panel {
            VStack(alignment: .leading, spacing: 10) {
                Text("PERMANENT UPGRADES").font(.caption.weight(.black)).foregroundStyle(.white.opacity(0.6))
                ForEach(MetaUpgradeKind.allCases, id: \.self) { kind in
                    let level = profile.metaLevel(kind)
                    let cost = MetaUpgradeKind.cost(forLevel: level)
                    HStack(spacing: 12) {
                        Image(systemName: kind.symbolName).frame(width: 28).foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(kind.displayName).font(.system(.subheadline, design: .rounded).weight(.heavy))
                            Text(kind.perLevelText).font(.caption).foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        HStack(spacing: 3) {
                            ForEach(0..<MetaUpgradeKind.maxLevel, id: \.self) { i in
                                Rectangle().fill(i < level ? Theme.accent : .white.opacity(0.15)).frame(width: 6, height: 14)
                            }
                        }
                        Button { profile.buyMeta(kind) } label: {
                            if let cost {
                                GoldLabel(amount: cost).font(.caption.weight(.heavy))
                            } else {
                                Text("MAX").font(.caption.weight(.black))
                            }
                        }
                        .frame(width: 78)
                        .disabled(cost == nil || profile.profile.gold < (cost ?? .max))
                        .opacity(cost == nil || profile.profile.gold >= (cost ?? 0) ? 1 : 0.45)
                    }
                }
            }
        }
    }
}
