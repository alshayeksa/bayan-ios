import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat(hex >> 16 & 0xFF) / 255,
            green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) { self.init(uiColor: UIColor(hex: hex, alpha: opacity)) }
}

/// Colours of one reading theme. Views take them from the environment.
struct Palette: Equatable {
    var isNight = false
    /// Screens and the mushaf page.
    var background: Color
    /// Bars and grouped areas.
    var bar: Color
    /// Cards and buttons on top of the background.
    var surface: Color
    var text: Color
    var muted: Color
    var border: Color
    /// Gold or green details: icons, progress, selected states.
    var accent: Color
    var accentSoft: Color
    /// Filled buttons and the hero card.
    var strong: Color
    var strongEnd: Color
    var onStrong: Color
    var danger: Color
    var page: PageColors

    struct PageColors: Equatable {
        var background: UInt32
        var ink: UInt32
        var selection: UInt32
        var selectionOpacity: CGFloat
        var frameBackground: UInt32
        var framePrimary: UInt32
        var frameSecondary: UInt32
        var frameAccent: UInt32
        var frameTitle: UInt32
    }
}

extension Palette {
    static func make(theme: ReadingTheme, isNight: Bool) -> Palette {
        if isNight { return .night }
        switch theme {
        case .pearl: return .pearl
        case .green: return .green
        case .ivory: return .ivory
        }
    }

    static let pearl = Palette(
        background: Color(hex: 0xFCFDF9), bar: Color(hex: 0xEEF6F0), surface: Color(hex: 0xFFFFFF),
        text: Color(hex: 0x1F5B45), muted: Color(hex: 0x66706B), border: Color(hex: 0xE3D3A8),
        accent: Color(hex: 0xB98E2F), accentSoft: Color(hex: 0xE6F3EA),
        strong: Color(hex: 0x1F5B45), strongEnd: Color(hex: 0x123D2E), onStrong: Color(hex: 0xFCFDF9),
        danger: Color(hex: 0xB04A3C),
        page: PageColors(
            background: 0xFCFDF9, ink: 0x171B18, selection: 0x178E87, selectionOpacity: 0.16,
            frameBackground: 0xFCFDF9, framePrimary: 0xC69A43, frameSecondary: 0x8B6724,
            frameAccent: 0x2F8063, frameTitle: 0x1F5B45
        )
    )

    static let green = Palette(
        background: Color(hex: 0xF4FBF6), bar: Color(hex: 0xDCEFE5), surface: Color(hex: 0xFBFEFC),
        text: Color(hex: 0x174C3B), muted: Color(hex: 0x557466), border: Color(hex: 0xB4D6C0),
        accent: Color(hex: 0x3F7F5B), accentSoft: Color(hex: 0xD2E8DA),
        strong: Color(hex: 0x2C6B4F), strongEnd: Color(hex: 0x174C3B), onStrong: Color(hex: 0xF4FBF6),
        danger: Color(hex: 0xB04A3C),
        page: PageColors(
            background: 0xF4FBF6, ink: 0x171B18, selection: 0x178E87, selectionOpacity: 0.16,
            frameBackground: 0xF4FBF6, framePrimary: 0xB89242, frameSecondary: 0x765A20,
            frameAccent: 0x5F9C78, frameTitle: 0x174C3B
        )
    )

    static let ivory = Palette(
        background: Color(hex: 0xFFFBEF), bar: Color(hex: 0xF6EED7), surface: Color(hex: 0xFFFEF8),
        text: Color(hex: 0x5A4722), muted: Color(hex: 0x7A6A48), border: Color(hex: 0xE3CE98),
        accent: Color(hex: 0xA87B1E), accentSoft: Color(hex: 0xF3E6C4),
        strong: Color(hex: 0x7B5D22), strongEnd: Color(hex: 0x4E3A14), onStrong: Color(hex: 0xFFFBEF),
        danger: Color(hex: 0xA5432F),
        page: PageColors(
            background: 0xFFF8E6, ink: 0x1D1810, selection: 0xB8892D, selectionOpacity: 0.2,
            frameBackground: 0xFFF8E8, framePrimary: 0xB8892D, frameSecondary: 0x7E5B1B,
            frameAccent: 0x178E87, frameTitle: 0x241B0F
        )
    )

    static let night = Palette(
        isNight: true,
        background: Color(hex: 0x0B0D0C), bar: Color(hex: 0x111614), surface: Color(hex: 0x171D1A),
        text: Color(hex: 0xEAF1EC), muted: Color(hex: 0xA9B6AE), border: Color(hex: 0x34433C),
        accent: Color(hex: 0xD2AC5A), accentSoft: Color(hex: 0x22302A),
        strong: Color(hex: 0x245642), strongEnd: Color(hex: 0x13332A), onStrong: Color(hex: 0xF4F8F5),
        danger: Color(hex: 0xE08A7B),
        page: PageColors(
            background: 0x0B0D0C, ink: 0xE7EEE9, selection: 0x5FB8B0, selectionOpacity: 0.24,
            frameBackground: 0x211D17, framePrimary: 0xC9A45C, frameSecondary: 0x8F7138,
            frameAccent: 0x5FB8B0, frameTitle: 0xF4E8C8
        )
    )
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.pearl
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}
