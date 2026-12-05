import Foundation
import UIKit

/// Bridges the 60 FPS simulation and SwiftUI. Only low-frequency values are
/// @Published; per-frame positions stay inside `world` and the renderer.
@MainActor
final class GameSession: ObservableObject {
    enum Phase: Equatable {
        case playing
        case paused
        case levelUp([UpgradeOption])
        case revivePrompt
        case finished(victory: Bool)
    }

    @Published private(set) var phase: Phase = .playing
    @Published private(set) var hp: Float
    @Published private(set) var maxHP: Float
    @Published private(set) var level = 1
    @Published private(set) var xpProgress: Double = 0
    @Published private(set) var seconds = 0
    @Published private(set) var kills = 0
    @Published private(set) var bossHealth: Float?
    @Published private(set) var bossName: String?
    @Published private(set) var banner: String?
    @Published private(set) var rerollAvailable = true
    @Published private(set) var reviveUsed = false
    @Published private(set) var goldDoubled = false
    @Published private(set) var isShowingAd = false
    @Published private(set) var loadout: [UpgradeOption] = []

    let world: SwarmWorld
    let ads: RewardedAdService
    /// Debug-only: picks upgrades and leaves the results screen on its own (CI smoke test).
    var autopilot = false
    /// Joystick vector, written by the HUD and read every frame (not published).
    var input: Vec2 = .zero

    /// Per-frame feedback for the renderer (camera shake etc.).
    private(set) var shakeImpulse: Float = 0

    private let hitHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let levelHaptic = UINotificationFeedbackGenerator()
    private var bannerTask: Task<Void, Never>?

    init(config: RunConfig, ads: RewardedAdService) {
        world = SwarmWorld(config: config)
        self.ads = ads
        hp = world.player.hp
        maxHP = world.player.maxHP
        refreshLoadout()
    }

    var goldEarned: Int { world.goldEarned * (goldDoubled ? 2 : 1) }
    var elapsed: Double { Double(world.elapsed) }
    var isRunning: Bool { phase == .playing }
    var adsAvailable: Bool { ads.isAvailable }

    // MARK: Frame loop

    func tick(dt: Float) {
        shakeImpulse = 0
        guard phase == .playing else { return }
        world.step(dt: dt, input: input)
        consumeEvents()
    }

    private func consumeEvents() {
        let e = world.events
        if e.hpChanged {
            hp = world.player.hp
            maxHP = world.player.maxHP
        }
        if e.playerHit {
            shakeImpulse = max(shakeImpulse, 0.25)
            hitHaptic.impactOccurred(intensity: 0.6)
        }
        if !e.explosions.isEmpty { shakeImpulse = max(shakeImpulse, 0.18) }
        if e.xpChanged || e.levelsGained > 0 {
            level = world.level
            xpProgress = world.xpProgress
        }
        if e.kills > 0 { kills = world.kills }
        let s = Int(world.elapsed)
        if s != seconds { seconds = s }

        if let boss = e.bossSpawned {
            bossName = boss == .finalBoss ? "VOXEL TITAN" : "CUBE BRUTE"
            showBanner(boss == .finalBoss ? "FINAL BOSS!" : "MINI-BOSS!")
            shakeImpulse = 0.6
        }
        if e.bossDefeated != nil { shakeImpulse = 0.8 }
        let bh = world.bossHealthFraction
        if bh != bossHealth {
            bossHealth = bh.map { ($0 * 50).rounded() / 50 }
            if bh == nil { bossName = nil }
        }

        if e.victory {
            phase = .finished(victory: true)
        } else if e.playerDied {
            phase = (reviveUsed || !ads.isAvailable) ? .finished(victory: false) : .revivePrompt
        } else if world.pendingLevelUps > 0 {
            levelHaptic.notificationOccurred(.success)
            rerollAvailable = true
            phase = .levelUp(world.makeUpgradeChoices())
        }
    }

    // MARK: Player actions

    func choose(_ option: UpgradeOption) {
        guard case .levelUp = phase else { return }
        world.apply(option)
        hp = world.player.hp
        maxHP = world.player.maxHP
        refreshLoadout()
        if world.pendingLevelUps > 0 {
            rerollAvailable = true
            phase = .levelUp(world.makeUpgradeChoices())
        } else {
            phase = .playing
        }
    }

    func rerollWithAd() {
        guard case .levelUp = phase, rerollAvailable, ads.isAvailable else { return }
        runAd(.rerollUpgrades) { [self] in
            guard case .levelUp = phase, world.pendingLevelUps > 0 else { return }
            rerollAvailable = false
            phase = .levelUp(world.makeUpgradeChoices())
        }
    }

    func reviveWithAd() {
        guard phase == .revivePrompt, ads.isAvailable else { return }
        runAd(.revive) { [self] in
            reviveUsed = true
            world.events.reset()
            world.revive()
            phase = .playing
            consumeEvents()
            shakeImpulse = 1
        }
    }

    func declineRevive() {
        guard phase == .revivePrompt else { return }
        phase = .finished(victory: false)
    }

    func doubleGoldWithAd() {
        guard case .finished = phase, !goldDoubled, ads.isAvailable else { return }
        runAd(.doubleGold) { [self] in goldDoubled = true }
    }

    func pause() { if phase == .playing { phase = .paused; input = .zero } }
    func resume() { if phase == .paused { phase = .playing } }

    // MARK: Helpers

    private func runAd(_ placement: RewardedPlacement, onReward: @escaping () -> Void) {
        guard !isShowingAd else { return }
        isShowingAd = true
        Task {
            let rewarded = await ads.showRewarded(for: placement)
            isShowingAd = false
            if rewarded { onReward() }
        }
    }

    private func refreshLoadout() {
        loadout = WeaponKind.allCases.compactMap { w in
            world.weapons[w].map { UpgradeOption(kind: .weapon(w), currentLevel: $0, rarity: .common) }
        } + PassiveKind.allCases.compactMap { p in
            world.passives[p].map { UpgradeOption(kind: .passive(p), currentLevel: $0, rarity: .common) }
        }
    }

    private func showBanner(_ text: String) {
        banner = text
        bannerTask?.cancel()
        bannerTask = Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if !Task.isCancelled { banner = nil }
        }
    }
}
