import SwiftUI

/// Floating virtual joystick: appears wherever the thumb lands.
struct JoystickView: View {
    let onChange: (Vec2) -> Void
    @State private var origin: CGPoint?
    @State private var knob: CGSize = .zero
    private let radius: CGFloat = 60

    var body: some View {
        GeometryReader { _ in
            ZStack {
                Color.clear.contentShape(Rectangle())
                if let origin {
                    Circle()
                        .fill(.white.opacity(0.25))
                        .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 3))
                        .frame(width: radius * 2, height: radius * 2)
                        .position(origin)
                    Circle()
                        .fill(.white.opacity(0.85))
                        .frame(width: 54, height: 54)
                        .position(x: origin.x + knob.width, y: origin.y + knob.height)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if origin == nil { origin = value.startLocation }
                        var d = value.translation
                        let len = sqrt(d.width * d.width + d.height * d.height)
                        if len > radius {
                            d.width *= radius / len
                            d.height *= radius / len
                        }
                        knob = d
                        // Screen up = world -Z (camera looks toward -Z).
                        onChange(Vec2(Float(d.width / radius), Float(d.height / radius)))
                    }
                    .onEnded { _ in
                        origin = nil
                        knob = .zero
                        onChange(.zero)
                    }
            )
        }
    }
}
