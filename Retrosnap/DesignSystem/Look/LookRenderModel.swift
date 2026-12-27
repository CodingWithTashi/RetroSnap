import Foundation

/// Everything `PhotoLookView` needs to draw one photo, derived from the camera's look and the edit sliders.
/// It began as `renderVals()` in the design's Photo component.
nonisolated struct LookRenderModel: Hashable, Sendable {
    let filters: [LookFilter]
    /// The film's curve. It and the glow are part of the developed picture, which `lookOpacity` fades in whole.
    let response: FilmResponse
    let glow: LookGlow
    let blurRadius: Double
    let lookOpacity: Double
    let tintHex: UInt32
    let tintOpacity: Double
    let flashOpacity: Double
    let fadeOpacity: Double
    let chromaOpacity: Double
    let scanOpacity: Double
    let vignetteOpacity: Double
    let grainOpacity: Double
    let grainSize: Double
    let grainColor: Double
    let leak: Int
    let leakOpacity: Double
    /// How far the tones have turned over, from 0 to 1.
    let solarise: Double
    let tone: PrintTone
    let toneOpacity: Double
    /// The rubbed places, and how strongly they are drawn.
    let burns: [Burn]
    let burnOpacity: Double
    let warmHex: UInt32
    let warmOpacity: Double
    let brightness: Double
    let contrast: Double
    let stamp: LookStamp
    let isFramed: Bool

    init(camera: CameraStyle, adjustments: PhotoAdjustments, framed: Bool, stampEnabled: Bool) {
        let look = camera.look
        let strength = Double(adjustments.intensity) / 100
        let grainScale = Double(adjustments.grain) / 50

        filters = look.filters
        response = look.response
        glow = look.glow
        blurRadius = look.blurRadius
        lookOpacity = strength
        tintHex = look.tintHex
        tintOpacity = look.tint * strength
        flashOpacity = look.flash * strength
        fadeOpacity = look.fade * strength
        chromaOpacity = look.chroma * strength
        scanOpacity = look.scan * strength
        vignetteOpacity = look.vignette * strength
        grainOpacity = min(1, look.grain * grainScale * (0.4 + 0.6 * strength))
        grainSize = look.grainSize
        grainColor = look.grainColor
        leak = adjustments.leak
        leakOpacity = adjustments.leak == 0 ? 0 : strength
        solarise = Double(min(100, max(0, adjustments.solarise))) / 100 * strength
        tone = adjustments.tone
        toneOpacity = adjustments.tone == .none ? 0 : Self.toneStrength * strength
        burns = adjustments.burns
        burnOpacity = adjustments.burns.isEmpty ? 0 : strength
        warmHex = adjustments.warmth >= 0 ? 0xFF8A00 : 0x2F6BFF
        warmOpacity = Double(abs(adjustments.warmth)) / 100
        brightness = 1 + Double(adjustments.exposure) / 100
        contrast = 1 + Double(adjustments.contrast) / 100
        stamp = stampEnabled && strength > 0.3 ? look.stamp : .none
        isFramed = framed && camera == .instant
    }

    /// A bath takes nearly all of a print's own colour, and leaves a trace of it.
    static let toneStrength = 0.92

    /// Light and contrast run as a second pass over the finished photo, only when they are set.
    var needsAdjustmentPass: Bool {
        brightness != 1 || contrast != 1
    }
}
