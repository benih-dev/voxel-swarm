import SwiftUI

@main
struct VoxelSwarmApp: App {
    @StateObject private var profile = ProfileStore()
    private let ads: RewardedAdService = SimulatedAdService()
    private let store: PurchaseService = SimulatedPurchaseService()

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
                }
                .transition(.opacity)
            } else {
                LobbyView(store: store, onPlay: startRun)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: session == nil)
        .task {
            // Used by the CI simulator smoke test to open straight into a run.
            if ProcessInfo.processInfo.environment["VOXEL_AUTOSTART"] == "1" { startRun() }
        }
    }

    private func startRun() {
        session = GameSession(config: profile.runConfig(), ads: ads)
    }
}
