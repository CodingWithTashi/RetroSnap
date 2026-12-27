import SwiftUI

/// The red, green and blue of a `0xRRGGBB` literal, each from 0 to 1.
nonisolated func rgbComponents(hex: UInt32) -> (red: Double, green: Double, blue: Double) {
    (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
}

extension Color {
    /// An sRGB colour from a `0xRRGGBB` literal, as written in the design files.
    nonisolated init(hex: UInt32, opacity: Double = 1) {
        let rgb = rgbComponents(hex: hex)
        self.init(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue, opacity: opacity)
    }
}

/// Colour tokens: bottle green and ivory, with pale butter for the one thing to press.
nonisolated enum RSColor {
    // Core
    static let ink = Color(hex: 0x0C1310)
    static let surface = Color(hex: 0x17211C)
    static let raised = Color(hex: 0x223029)
    static let paper = Color(hex: 0xF3EBD8)
    static let secondaryText = Color(hex: 0x9FAEA3)
    static let butter = Color(hex: 0xF1D48A)
    static let record = Color(hex: 0xE5483B)
    static let destructive = Color(hex: 0xFF8A7A)

    // The camera body: green leatherette over an ivory enamel base
    static let leather = Color(hex: 0x1F3B31)
    static let enamel = Color(hex: 0xEBE1C8)
    static let enamelShade = Color(hex: 0xCDBF9F)
    /// The darkroom's red light.
    static let safelight = Color(hex: 0xFF3B1F)
    /// White paper as it looks under that light.
    static let safelitPaper = Color(hex: 0xFF5A3C)

    // Text on fills
    static let onButter = Color(hex: 0x1C1A0C)
    static let onPaper = Color(hex: 0x1A1714)
    static let onAccent = Color(hex: 0x17120C)
    /// Quieter than paper: card descriptions and unselected camera names.
    static let tertiaryText = Color(hex: 0xC9D2C6)

    // Controls
    static let toggleOff = Color(hex: 0x35453C)
    static let hairline = Color(hex: 0xF3EBD8, opacity: 0.07)

    // Prints
    static let printFrameHex: UInt32 = 0xF7F3EC
    static let printFrame = Color(hex: printFrameHex)
    static let printPaper = Color(hex: 0xFBF8F2)
    static let photoBacking = Color(hex: 0x1A1714)
    static let stamp = Color(hex: 0xFF8A2A)

    /// "Blurred ink": the tint laid over a backdrop blur for controls floating on the viewfinder.
    static func glass(_ opacity: Double = 0.45) -> Color {
        Color(hex: 0x0F1714, opacity: opacity)
    }

    /// Ink at partial opacity, for sheets and bars over content.
    static func ink(_ opacity: Double) -> Color {
        Color(hex: 0x0C1310, opacity: opacity)
    }
}
