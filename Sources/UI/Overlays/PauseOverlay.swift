import SwiftUI

struct PauseOverlay: View {
    let onResume: () -> Void
    let onQuit: () -> Void

    var body: some View {
        ZStack {
            Theme.backdrop.ignoresSafeArea()
            Panel {
                VStack(spacing: 14) {
                    Text("PAUSED").font(.system(size: 32, weight: .black, design: .rounded))
                    Button("Resume", action: onResume).buttonStyle(BlockButtonStyle())
                    Button("Quit run (keep gold)", action: onQuit)
                        .buttonStyle(BlockButtonStyle(color: Theme.hp))
                }
                .foregroundStyle(Theme.ink)
            }
            .padding(40)
        }
    }
}
