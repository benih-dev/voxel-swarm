import Combine
import RealityKit
import SwiftUI

/// Hosts a non-AR `ARView` and drives the simulation from RealityKit's
/// per-frame update event. (RealityView needs iOS 18; ARView covers iOS 17.)
struct GameSceneView: UIViewRepresentable {
    let session: GameSession

    func makeCoordinator() -> Coordinator { Coordinator(session: session) }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(UIColor(red: 0.53, green: 0.78, blue: 0.95, alpha: 1))
        view.renderOptions.insert(.disableMotionBlur)
        view.renderOptions.insert(.disableDepthOfField)
        view.renderOptions.insert(.disableHDR)
        view.renderOptions.insert(.disableCameraGrain)
        view.isUserInteractionEnabled = false
        context.coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.detach()
    }

    @MainActor
    final class Coordinator {
        let session: GameSession
        let renderer: SwarmRenderer
        private var updates: Cancellable?
        private let anchor = AnchorEntity(world: .zero)

        init(session: GameSession) {
            self.session = session
            renderer = SwarmRenderer(character: session.world.config.character)
        }

        func attach(to view: ARView) {
            anchor.addChild(renderer.root)
            view.scene.addAnchor(anchor)
            updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
                let dt = Float(min(event.deltaTime, 1.0 / 20.0))
                MainActor.assumeIsolated {
                    self?.frame(dt: dt)
                }
            }
        }

        private func frame(dt: Float) {
            session.tick(dt: dt)
            renderer.sync(session.world, dt: dt, shakeImpulse: session.shakeImpulse)
        }

        func detach() {
            updates?.cancel()
            updates = nil
        }
    }
}
