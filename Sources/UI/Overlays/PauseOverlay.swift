import SwiftUI

struct PauseOverlay: View {
    let onResume: () -> Void
    let onQuit: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            Panel {
                VStack(spacing: 14) {
                    Text("PAUSED").font(.system(size: 32, weight: .black, design: .rounded))
                    Button("Resume", action: onResume).buttonStyle(BlockButtonStyle())
                    Button("Quit run (keep gold)", action: onQuit)
                        .buttonStyle(BlockButtonStyle(color: Color(white: 0.3)))
                }
                .foregroundStyle(.white)
            }
            .padding(40)
        }
    }
}
