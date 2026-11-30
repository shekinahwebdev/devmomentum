import SwiftUI

struct DMColors: Sendable {
    var scheme: ColorScheme

    var background: Color { scheme == .dark ? Color(hex: 0x0C0E10) : Color(hex: 0xF6F7F9) }
    var sidebar: Color { scheme == .dark ? Color(hex: 0x111315) : Color(hex: 0xFFFFFF) }
    var secondaryBackground: Color { scheme == .dark ? Color(hex: 0x15181B) : Color(hex: 0xFFFFFF) }
    var elevated: Color { scheme == .dark ? Color(hex: 0x1C2024) : Color(hex: 0xF3F4F6) }
    var accent: Color { scheme == .dark ? Color(hex: 0x10B981) : Color(hex: 0x059669) }
    var accentText: Color { scheme == .dark ? Color(hex: 0x6EE7B7) : Color(hex: 0x047857) }
    var text: Color { scheme == .dark ? Color(hex: 0xF5F7FA) : Color(hex: 0x14171A) }
    var textSecondary: Color { scheme == .dark ? Color(hex: 0x9299A3) : Color(hex: 0x5E6772) }
    var muted: Color { scheme == .dark ? Color(hex: 0x626A75) : Color(hex: 0x8A929C) }
    var border: Color { scheme == .dark ? Color(hex: 0x252A30) : Color(hex: 0xE4E7EB) }
    var warning: Color { scheme == .dark ? Color(hex: 0xFBBF24) : Color(hex: 0xD97706) }
    var critical: Color { scheme == .dark ? Color(hex: 0xF87171) : Color(hex: 0xDC2626) }
    var onAccent: Color { Color(hex: 0x022C22) }
    var chartTrack: Color { scheme == .dark ? Color(hex: 0x30363D) : Color(hex: 0xE2E8F0) }
}

private struct DMColorsKey: EnvironmentKey {
    static let defaultValue = DMColors(scheme: .dark)
}

extension EnvironmentValues {
    var dmColors: DMColors {
        get { self[DMColorsKey.self] }
        set { self[DMColorsKey.self] = newValue }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

extension View {
    func dmScreen() -> some View {
        modifier(DMScreenModifier())
    }
}

private struct DMScreenModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .environment(\.dmColors, DMColors(scheme: scheme))
            .tint(DMColors(scheme: scheme).accent)
            .foregroundStyle(DMColors(scheme: scheme).text)
            .background(DMColors(scheme: scheme).background)
    }
}
