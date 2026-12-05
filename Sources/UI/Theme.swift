import SwiftUI

enum Theme {
    static let gold = Color(red: 1, green: 0.8, blue: 0.2)
    static let xp = Color(red: 0.35, green: 1, blue: 0.55)
    static let hp = Color(red: 1, green: 0.3, blue: 0.35)
    static let panel = Color.white
    static let accent = Color(red: 0.2, green: 0.62, blue: 1)
    static let goldDeep = Color(red: 0.93, green: 0.6, blue: 0.05)
    static let ink = Color(red: 0.16, green: 0.2, blue: 0.36)
    static let lavender = Color(red: 0.62, green: 0.48, blue: 1)
    static let sky = Color(red: 0.62, green: 0.87, blue: 1)
    /// Light tint behind in-game overlays: dims the action without going dark.
    static let backdrop = Color(red: 0.55, green: 0.8, blue: 1).opacity(0.55)
    static let lobbyBackground = LinearGradient(
        colors: [Color(red: 0.55, green: 0.84, blue: 1), Color(red: 0.8, green: 0.93, blue: 1), Color(red: 1, green: 0.9, blue: 0.72)],
        startPoint: .top, endPoint: .bottom
    )

    static func rarity(_ r: Rarity) -> Color {
        switch r {
        case .common: return Color(red: 0.42, green: 0.52, blue: 0.64)
        case .rare: return Color(red: 0.3, green: 0.6, blue: 1)
        case .epic: return Color(red: 0.75, green: 0.4, blue: 1)
        }
    }

    static func character(_ c: CharacterKind) -> Color { Color(VoxelLibrary.characterColor(c)) }
}

/// Chunky "voxel" button style used across menus.
struct BlockButtonStyle: ButtonStyle {
    var color: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.heavy))
            .foregroundStyle(.white)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color)
                    .shadow(color: color.opacity(0.6), radius: 0, x: 0, y: configuration.isPressed ? 1 : 5)
            )
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct GoldLabel: View {
    let amount: Int
    var body: some View {
        Label("\(amount)", systemImage: "dollarsign.circle.fill")
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(Theme.goldDeep)
            .monospacedDigit()
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .foregroundStyle(Theme.ink)
            .background(Theme.panel.opacity(0.92), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: Theme.ink.opacity(0.12), radius: 10, y: 4)
    }
}

func formatTime(_ seconds: Int) -> String {
    String(format: "%d:%02d", seconds / 60, seconds % 60)
}
