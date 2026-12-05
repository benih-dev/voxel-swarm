import SwiftUI

@main
struct VoxelSwarmApp: App {
    @StateObject private var profile = ProfileStore()
    #if DEBUG
    private let ads: RewardedAdService = SimulatedAdService()
    #else
    private let ads: RewardedAdService = UnavailableAdService()
    #endif
    private let store: PurchaseService = StoreKitPurchaseService()

    var body: some Scene {
        WindowGroup {
            RootView(ads: ads, store: store)
                .environmentObject(profile)
                .preferredColorScheme(.light)
                .statusBarHidden()
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var profile: ProfileStore
    let ads: RewardedAdService
    let store: PurchaseService
    @State private var session: GameSession?

    var body: some View {
        ZStack {
            if let session {
                GameView(session: session) { gold in
                    profile.recordRun(gold: gold, elapsed: session.elapsed, kills: session.kills)
                    self.session = nil
                    #if DEBUG
                    replayIfAutopilot()
                    #endif
                }
                .transition(.opacity)
            } else {
                LobbyView(store: store, onPlay: startRun)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: session == nil)
        .task {
            store.start(
                grant: { [profile] in profile.grant($0, transactionID: $1) },
                revoke: { [profile] in profile.revoke($0) }
            )
            let owned = await store.ownedNonConsumables(syncWithAppStore: false)
            owned.forEach { profile.grant($0) }
            if !owned.contains(.doubleGold) { profile.revoke(.doubleGold) }
        }
        #if DEBUG
        .task {
            // Used by the CI simulator smoke test to open straight into a run.
            if ProcessInfo.processInfo.environment["VOXEL_AUTOSTART"] == "1" { startRun() }
        }
        #endif
    }

    #if DEBUG
    @State private var autopilotRuns = 1

    /// The CI smoke test plays a second run to check that restarting from the lobby works.
    private func replayIfAutopilot() {
        guard ProcessInfo.processInfo.environment["VOXEL_AUTOPILOT"] == "1", autopilotRuns < 2 else { return }
        autopilotRuns += 1
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            startRun()
        }
    }
    #endif

    private func startRun() {
        let run = GameSession(config: profile.runConfig(), ads: ads)
        #if DEBUG
        run.autopilot = ProcessInfo.processInfo.environment["VOXEL_AUTOPILOT"] == "1"
        #endif
        session = run
    }
}
