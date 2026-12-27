import Foundation

/// One step of a film's colour balance. The first five are the CSS `filter` functions.
nonisolated enum LookFilter: Hashable, Sendable {
    case sepia(Double)
    case saturate(Double)
    case contrast(Double)
    case brightness(Double)
    case hueRotate(degrees: Double)
    /// Black and white, by what the emulsion can see: 0 as the eye does, towards 1 blue and little red
    /// (pale skies, dark skin and brick), towards -1 red as through a red filter (dark skies).
    case blackAndWhite(sees: Double)
}

nonisolated enum LookStamp: Hashable, Sendable {
    case none
    case date
    case vhs
}

/// Red, green and blue from 0 to 1, as the shaders take them.
nonisolated struct LookRGB: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    static let black = LookRGB(0, 0, 0)
    static let white = LookRGB(1, 1, 1)
    static let middle = LookRGB(0.5, 0.5, 0.5)
}

/// How a film answers light: an S curve for each colour, and the range a print of it has.
nonisolated struct FilmResponse: Hashable, Sendable {
    /// 1 is a straight line. More is a steeper curve with a softer toe and shoulder; less is flatter.
    let contrast: Double
    /// The level of each colour that develops to mid-grey. Lower makes that colour brighter.
    let middle: LookRGB
    /// What no light at all prints as: the film's fog, never quite black.
    let black: LookRGB
    /// What full light prints as: the paper, never quite white.
    let white: LookRGB

    /// Leaves the picture as it is.
    static let straight = FilmResponse(contrast: 1, middle: .middle, black: .black, white: .white)
}

/// The light that spreads from the brightest places: halation in the film, or bloom in the lens.
nonisolated struct LookGlow: Hashable, Sendable {
    let amount: Double
    /// Red for halation, near white for bloom.
    let color: LookRGB
    /// How far it spreads, as a fraction of the photo's width.
    let radius: Double
    /// How bright a place has to be before it glows, from 0 to 1.
    let knee: Double

    static let none = LookGlow(amount: 0, color: .white, radius: 0, knee: 1)
}

/// A film's recipe. The first five came from the `LOOKS` table in the design's Photo component and have
/// since been rebuilt, like the six after them, on how each film stock or process really renders light.
nonisolated struct CameraLook: Hashable, Sendable {
    /// The colour balance, run first.
    let filters: [LookFilter]
    let response: FilmResponse
    let glow: LookGlow
    /// How soft the lens is, in points.
    let blurRadius: Double
    let tintHex: UInt32
    let tint: Double
    let flash: Double
    let fade: Double
    let chroma: Double
    let scan: Double
    let vignette: Double
    let grain: Double
    /// The size of the grain's clumps: 1 for a fine 35mm film.
    let grainSize: Double
    /// How much colour the grain has: none on black-and-white film, a lot on a digital sensor.
    let grainColor: Double
    let stamp: LookStamp
}

extension CameraStyle {
    nonisolated var look: CameraLook {
        switch self {
        case .film:
            // Daylight colour negative: gold in the light, a little blue left in the shadows, and a red glow
            // where the sun got through to the back of the film.
            CameraLook(
                filters: [.saturate(1.16), .hueRotate(degrees: -4)],
                response: FilmResponse(
                    contrast: 1.2, middle: LookRGB(0.465, 0.49, 0.535),
                    black: LookRGB(0.035, 0.045, 0.075), white: LookRGB(1, 0.975, 0.915)
                ),
                glow: LookGlow(amount: 0.55, color: LookRGB(1, 0.42, 0.16), radius: 0.012, knee: 0.7),
                blurRadius: 0, tintHex: 0xFF9A2E, tint: 0.06, flash: 0, fade: 0,
                chroma: 0, scan: 0, vignette: 0.42,
                grain: 0.26, grainSize: 1, grainColor: 0.3, stamp: .date
            )
        case .disposable:
            // A plastic lens and a flash: hard contrast, a green cast in the dark, light blooming off anything white.
            CameraLook(
                filters: [.saturate(1.3)],
                response: FilmResponse(
                    contrast: 1.34, middle: LookRGB(0.45, 0.465, 0.52),
                    black: LookRGB(0.02, 0.035, 0.03), white: LookRGB(1, 0.99, 0.93)
                ),
                glow: LookGlow(amount: 0.4, color: LookRGB(1, 0.85, 0.7), radius: 0.022, knee: 0.74),
                blurRadius: 0.3, tintHex: 0xFFCF5A, tint: 0.06, flash: 0.7, fade: 0,
                chroma: 0, scan: 0, vignette: 0.55,
                grain: 0.42, grainSize: 1.25, grainColor: 0.35, stamp: .date
            )
        case .instant:
            // An instant print: soft, low in contrast, milky blue shadows and cream highlights.
            CameraLook(
                filters: [.saturate(0.84)],
                response: FilmResponse(
                    contrast: 0.94, middle: LookRGB(0.46, 0.475, 0.5),
                    black: LookRGB(0.1, 0.115, 0.135), white: LookRGB(0.985, 0.955, 0.885)
                ),
                glow: LookGlow(amount: 0.35, color: LookRGB(1, 0.95, 0.85), radius: 0.03, knee: 0.68),
                blurRadius: 0.45, tintHex: 0xFFB9A0, tint: 0.06, flash: 0, fade: 0,
                chroma: 0, scan: 0, vignette: 0.32,
                grain: 0.14, grainSize: 0.8, grainColor: 0.2, stamp: .none
            )
        case .digicam:
            // An early digital sensor: cool, crisp, noisy in colour, with highlights that bloom as they blow out.
            CameraLook(
                filters: [.saturate(1.15)],
                response: FilmResponse(
                    contrast: 1.28, middle: LookRGB(0.51, 0.49, 0.455),
                    black: LookRGB(0.01, 0.012, 0.035), white: LookRGB(0.97, 0.985, 1)
                ),
                glow: LookGlow(amount: 0.6, color: LookRGB(0.85, 0.92, 1), radius: 0.014, knee: 0.76),
                blurRadius: 0, tintHex: 0x3D7DFF, tint: 0.1, flash: 0.15, fade: 0,
                chroma: 0, scan: 0, vignette: 0.12,
                grain: 0.1, grainSize: 0.7, grainColor: 0.9, stamp: .date
            )
        case .camcorder:
            // Tape: smeared colour, lifted blacks, scanlines, and bleed at the edges.
            CameraLook(
                filters: [.saturate(1.45)],
                response: FilmResponse(
                    contrast: 1, middle: LookRGB(0.49, 0.48, 0.47),
                    black: LookRGB(0.06, 0.065, 0.085), white: LookRGB(0.97, 0.975, 0.96)
                ),
                glow: LookGlow(amount: 0.45, color: LookRGB(1, 0.9, 0.95), radius: 0.03, knee: 0.66),
                blurRadius: 0.7, tintHex: 0x20D0C0, tint: 0.07, flash: 0, fade: 0,
                chroma: 0.5, scan: 0.4, vignette: 0.32,
                grain: 0.22, grainSize: 1.1, grainColor: 0.8, stamp: .vhs
            )
        case .nocturne:
            // Fast black-and-white film pushed hard, shot through a red filter: deep skies and heavy grain.
            CameraLook(
                filters: [.blackAndWhite(sees: -0.4)],
                response: FilmResponse(
                    contrast: 1.5, middle: LookRGB(0.5, 0.5, 0.5),
                    black: LookRGB(0.02, 0.02, 0.026), white: LookRGB(0.975, 0.97, 0.96)
                ),
                glow: LookGlow(amount: 0.4, color: LookRGB(1, 1, 1), radius: 0.016, knee: 0.72),
                blurRadius: 0, tintHex: 0x808080, tint: 0, flash: 0, fade: 0,
                chroma: 0, scan: 0, vignette: 0.6,
                grain: 0.6, grainSize: 1.35, grainColor: 0, stamp: .none
            )
        case .tintype:
            // A wet plate on blackened iron: it sees blue and little red, and has no white brighter than dull metal.
            CameraLook(
                filters: [.blackAndWhite(sees: 0.85)],
                response: FilmResponse(
                    contrast: 1.35, middle: LookRGB(0.5, 0.52, 0.56),
                    black: LookRGB(0.075, 0.058, 0.048), white: LookRGB(0.86, 0.8, 0.7)
                ),
                glow: LookGlow(amount: 0.2, color: LookRGB(1, 0.95, 0.9), radius: 0.02, knee: 0.75),
                blurRadius: 0.4, tintHex: 0x6B5A48, tint: 0, flash: 0, fade: 0,
                chroma: 0, scan: 0, vignette: 1,
                grain: 0.3, grainSize: 1.2, grainColor: 0, stamp: .none
            )
        case .blueprint:
            // A cyanotype: Prussian blue where the picture is dark, paper where it is light.
            CameraLook(
                filters: [.blackAndWhite(sees: 0.6)],
                response: FilmResponse(
                    contrast: 1.25, middle: LookRGB(0.66, 0.54, 0.4),
                    black: LookRGB(0.015, 0.07, 0.235), white: LookRGB(0.9, 0.94, 0.965)
                ),
                glow: .none,
                blurRadius: 0, tintHex: 0x0B4FA8, tint: 0, flash: 0, fade: 0,
                chroma: 0, scan: 0, vignette: 0.2,
                grain: 0.2, grainSize: 1, grainColor: 0, stamp: .none
            )
        case .nightBus:
            // Tungsten cinema film at night: teal shadows, and a red halo round every lamp.
            CameraLook(
                filters: [.saturate(1.2), .hueRotate(degrees: -4)],
                response: FilmResponse(
                    contrast: 1.22, middle: LookRGB(0.52, 0.49, 0.455),
                    black: LookRGB(0.02, 0.05, 0.075), white: LookRGB(1, 0.97, 0.93)
                ),
                glow: LookGlow(amount: 0.9, color: LookRGB(1, 0.26, 0.1), radius: 0.016, knee: 0.6),
                blurRadius: 0, tintHex: 0x1FA8A0, tint: 0.08, flash: 0, fade: 0,
                chroma: 0.08, scan: 0, vignette: 0.45,
                grain: 0.3, grainSize: 1.1, grainColor: 0.35, stamp: .none
            )
        case .attic:
            // Colour film found years out of date: fogged, faded, and gone towards magenta.
            CameraLook(
                filters: [.saturate(0.8), .hueRotate(degrees: 8)],
                response: FilmResponse(
                    contrast: 0.88, middle: LookRGB(0.43, 0.485, 0.46),
                    black: LookRGB(0.13, 0.09, 0.125), white: LookRGB(0.985, 0.925, 0.9)
                ),
                glow: LookGlow(amount: 0.25, color: LookRGB(1, 0.8, 0.85), radius: 0.025, knee: 0.72),
                blurRadius: 0.25, tintHex: 0xE04A9A, tint: 0.06, flash: 0, fade: 0,
                chroma: 0, scan: 0, vignette: 0.34,
                grain: 0.5, grainSize: 1.3, grainColor: 0.4, stamp: .none
            )
        case .ember:
            // Redscale, film loaded backwards so the light meets the red layer first: black through red and orange to yellow.
            CameraLook(
                filters: [.blackAndWhite(sees: -0.2)],
                response: FilmResponse(
                    contrast: 1.3, middle: LookRGB(0.28, 0.6, 0.86),
                    black: LookRGB(0.09, 0.012, 0), white: LookRGB(1, 0.88, 0.42)
                ),
                glow: LookGlow(amount: 0.5, color: LookRGB(1, 0.5, 0.15), radius: 0.014, knee: 0.72),
                blurRadius: 0, tintHex: 0xFF3A12, tint: 0, flash: 0, fade: 0,
                chroma: 0, scan: 0, vignette: 0.55,
                grain: 0.35, grainSize: 1.15, grainColor: 0, stamp: .none
            )
        }
    }
}
