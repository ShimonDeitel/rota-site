import SwiftUI

/// Chalkboard chore chart: chalk-dust sage canvas by day, true blackboard slate-green-black
/// by night, with a bright chalk-coral accent and an 8-color "wedge" palette for members and
/// wheel slices. Not Field's charcoal/orange lens barrel, not Headshot's navy/cream passport,
/// not the cream/ink/amber template — Rota owns this hand-chalked, playful look.
enum RotaColor {
    static let canvas = Color(light: Color(hex: 0xEDF3E8), dark: Color(hex: 0x152420))
    static let panel = Color(light: Color(hex: 0xFBFDF7), dark: Color(hex: 0x1F332C))
    static let ink = Color(light: Color(hex: 0x1C2B22), dark: Color(hex: 0xF3F8F0))
    static let inkMuted = Color(light: Color(hex: 0x62705F), dark: Color(hex: 0x9BAC9C))
    static let chalkCoral = Color(hex: 0xFF6F59)
    static let chalkCoralDeep = Color(hex: 0xD8523F)
    static let chalkYellow = Color(hex: 0xFFC93C)
    static let hairline = Color(light: Color(hex: 0xDCE6D6), dark: Color(hex: 0x2C4038))

    /// Fixed 8-hue "chalk marker" palette. Members and wheel wedges cycle through this by
    /// their `colorTag` index so colors stay stable and distinct.
    static let wedgePalette: [Color] = [
        Color(hex: 0xFF6F59), // coral
        Color(hex: 0x3FB6A6), // teal
        Color(hex: 0xFFC145), // gold
        Color(hex: 0x9B7EDE), // violet
        Color(hex: 0x4FA8E0), // sky
        Color(hex: 0xFF8FB1), // pink
        Color(hex: 0x74C365), // green
        Color(hex: 0xFF9F45)  // orange
    ]

    static func wedge(_ index: Int) -> Color {
        wedgePalette[((index % wedgePalette.count) + wedgePalette.count) % wedgePalette.count]
    }
}

/// Hand-chalked typography: every weight rides the `.rounded` system design so headlines,
/// tags, and numbers all read as friendly chalk-marker lettering rather than instrument type.
enum RotaFont {
    static func title(_ size: CGFloat = 28) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func headline(_ size: CGFloat = 17) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
    static func value(_ size: CGFloat = 22) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func tag(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
    static func body(_ size: CGFloat = 16) -> Font { .system(size: size, weight: .regular, design: .rounded) }
    static func caption(_ size: CGFloat = 11) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }

    init(light: Color, dark: Color) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}
