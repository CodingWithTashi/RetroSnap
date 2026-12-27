import Foundation

/// The numbers the Metal look functions take, worked out once from a render model.
/// The SwiftUI shaders and the Core Image kernels both read them from here.
nonisolated struct LookUniforms: Hashable, Sendable {
    /// One CSS filter step as the shader reads it.
    struct Operation: Hashable, Sendable {
        /// 0 none, 1 sepia, 2 saturate, 3 contrast, 4 brightness, 5 hue-rotate, 6 black and white.
        let kind: Double
        /// The filter's amount; radians for hue-rotate.
        let amount: Double

        static let none = Operation(kind: 0, amount: 0)
    }

    /// Raw sRGB components and an opacity, so the shader sees the same numbers CSS does.
    struct Color: Hashable, Sendable {
        let red: Double
        let green: Double
        let blue: Double
        let opacity: Double

        init(hex: UInt32, opacity: Double) {
            (red, green, blue) = rgbComponents(hex: hex)
            self.opacity = opacity
        }

        init(_ rgb: LookRGB, opacity: Double = 1) {
            red = rgb.red
            green = rgb.green
            blue = rgb.blue
            self.opacity = opacity
        }
    }

    /// The length of the filter chain in the shader.
    static let operationCount = 5

    let operations: [Operation]
    /// The film's curve: its contrast, then the level of each colour that develops to mid-grey.
    let curve: Double
    let middle: Color
    /// What no light and full light print as.
    let black: Color
    let white: Color
    /// The glow's colour with its strength as the opacity, how bright a place must be to glow, and how
    /// far it spreads as a fraction of the photo's width.
    let glow: Color
    let glowKnee: Double
    let glowRadius: Double
    let tint: Color
    let warm: Color
    let flash: Double
    let fade: Double
    let chroma: Double
    let scan: Double
    let vignette: Double
    let grain: Double
    let grainSize: Double
    let grainColor: Double
    /// Which light leak, and how strong.
    let leak: Double
    let leakOpacity: Double
    /// How far the tones have turned over, then which toning bath and how strong.
    let solarise: Double
    let tone: Double
    let toneOpacity: Double
    let brightness: Double
    let contrast: Double

    init(_ model: LookRenderModel) {
        operations = Self.operations(model.filters)
        curve = model.response.contrast
        middle = Color(model.response.middle)
        black = Color(model.response.black)
        white = Color(model.response.white)
        glow = Color(model.glow.color, opacity: model.glow.amount)
        glowKnee = model.glow.knee
        glowRadius = model.glow.radius
        tint = Color(hex: model.tintHex, opacity: model.tintOpacity)
        warm = Color(hex: model.warmHex, opacity: model.warmOpacity)
        flash = model.flashOpacity
        fade = model.fadeOpacity
        chroma = model.chromaOpacity
        scan = model.scanOpacity
        vignette = model.vignetteOpacity
        grain = model.grainOpacity
        grainSize = model.grainSize
        grainColor = model.grainColor
        leak = Double(model.leak)
        leakOpacity = model.leakOpacity
        solarise = model.solarise
        tone = Double(model.tone.kind)
        toneOpacity = model.toneOpacity
        brightness = model.brightness
        contrast = model.contrast
    }

    /// A filter chain as exactly `operationCount` steps, padded with steps that do nothing.
    static func operations(_ filters: [LookFilter]) -> [Operation] {
        let steps = filters.prefix(operationCount).map { filter in
            switch filter {
            case .sepia(let amount): Operation(kind: 1, amount: amount)
            case .saturate(let amount): Operation(kind: 2, amount: amount)
            case .contrast(let amount): Operation(kind: 3, amount: amount)
            case .brightness(let amount): Operation(kind: 4, amount: amount)
            case .hueRotate(let degrees): Operation(kind: 5, amount: degrees * .pi / 180)
            case .blackAndWhite(let sees): Operation(kind: 6, amount: sees)
            }
        }
        return steps + Array(repeating: .none, count: operationCount - steps.count)
    }
}
