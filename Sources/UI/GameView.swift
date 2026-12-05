import SwiftUI

struct GameView: View {
    @ObservedObject var session: GameSession
    let onExit: (Int) -> Void

    var body: some View {
        ZStack {
            GameSceneView(session: session)
                .ignoresSafeArea()

            JoystickView { session.input = $0 }
                .ignoresSafeArea()
                .allowsHitTesting(session.isRunning)

            HUDView(session: session)
                .allowsHitTesting(session.isRunning)

            overlay
        }
        .background(Color.black)
    }

    @ViewBuilder
    private var overlay: some View {
        switch session.phase {
        case .playing:
            EmptyView()
        case .paused:
            PauseOverlay(onResume: session.resume) { onExit(session.goldEarned) }
        case .levelUp(let options):
            UpgradeOverlay(session: session, options: options)
        case .revivePrompt:
            ReviveOverlay(session: session)
        case .finished(let victory):
            GameOverView(session: session, victory: victory) { onExit(session.goldEarned) }
        }
    }
}
