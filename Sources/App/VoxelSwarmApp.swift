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
                .preferredColorScheme(.dark)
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
                LobbyView(store: store) {
                    session = GameSession(config: profile.runConfig(), ads: ads)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: session == nil)
    }
}
