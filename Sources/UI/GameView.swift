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
        .background(Theme.sky)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        #if DEBUG
        .task(id: session.phase) { await runAutopilot() }
        #endif
    }

    #if DEBUG
    private func runAutopilot() async {
        guard session.autopilot else { return }
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        guard !Task.isCancelled else { return }
        switch session.phase {
        case .levelUp(let options):
            if let first = options.first { session.choose(first) }
        case .finished:
            onExit(session.goldEarned)
        default:
            break
        }
    }
    #endif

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
