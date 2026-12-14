import SwiftUI

enum Theme {
    static let background = Color(hex: "0B0B0D")
    static let surface = Color(hex: "151518")
    static let surfaceElevated = Color(hex: "1E1E22")
    static let border = Color.white.opacity(0.08)

    static let accent = Color(hex: "E8A81A")
    static let accentDark = Color(hex: "B88210")
    static let accentTint = Color(hex: "E8A81A").opacity(0.18)

    static let textPrimary = Color.white
    static let textSecondary = Color(hex: "9A9AA2")
    static let textTertiary = Color(hex: "66666E")

    static let danger = Color(hex: "E5484D")
    static let success = Color(hex: "30A46C")

    static let profileColors: [String] = [
        "E5484D",
        "E8A81A",
        "30A46C",
        "3B82F6",
        "8B5CF6",
        "EC4899"
    ]
}

extension Color {
    init(hex: String) {
        let sanitized = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch sanitized.count {
        case 6:
            (r, g, b, a) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF, 255)
        case 8:
            (r, g, b, a) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b, a) = (255, 255, 255, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

struct LitCardStyle: ViewModifier {
    var cornerRadius: CGFloat = 14
    var background: Color = Theme.surface

    func body(content: Content) -> some View {
        content
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
    }
}

extension View {
    func litCard(cornerRadius: CGFloat = 14, background: Color = Theme.surface) -> some View {
        modifier(LitCardStyle(cornerRadius: cornerRadius, background: background))
    }
}
