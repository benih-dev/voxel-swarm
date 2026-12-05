import SwiftUI

enum Theme {
    static let gold = Color(red: 1, green: 0.8, blue: 0.2)
    static let xp = Color(red: 0.35, green: 1, blue: 0.55)
    static let hp = Color(red: 1, green: 0.3, blue: 0.35)
    static let panel = Color(red: 0.1, green: 0.11, blue: 0.16)
    static let accent = Color(red: 0.3, green: 0.75, blue: 1)

    static func rarity(_ r: Rarity) -> Color {
        switch r {
        case .common: return Color(white: 0.75)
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
            .foregroundStyle(Theme.gold)
            .monospacedDigit()
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .background(Theme.panel.opacity(0.95), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(.white.opacity(0.08), lineWidth: 1))
    }
}

func formatTime(_ seconds: Int) -> String {
    String(format: "%d:%02d", seconds / 60, seconds % 60)
}
