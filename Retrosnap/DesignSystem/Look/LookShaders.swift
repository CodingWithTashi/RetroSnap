import SwiftUI

/// The only place the Metal look shaders are called as SwiftUI effects, so names and argument order live in one spot.
nonisolated enum LookShaders {
    /// The light that spreads from the brightest places, before it is blurred and screened over the picture.
    static func glowSource(_ model: LookRenderModel) -> Shader {
        let uniforms = LookUniforms(model)
        return ShaderLibrary.rsGlowSource(color(uniforms.glow), .float(uniforms.glowKnee))
    }

    /// The film's colour balance and its curve.
    static func develop(_ model: LookRenderModel) -> Shader {
        develop(LookUniforms.operations(model.filters), response: model.response)
    }

    /// A chain of filters by itself, with no film behind it.
    static func filterChain(_ filters: [LookFilter]) -> Shader {
        develop(LookUniforms.operations(filters), response: .straight)
    }

    private static func develop(_ operations: [LookUniforms.Operation], response: FilmResponse) -> Shader {
        let steps = operations.map { Shader.Argument.float2($0.kind, $0.amount) }
        let middle = response.middle
        return ShaderLibrary.rsDevelop(
            steps[0], steps[1], steps[2], steps[3], steps[4],
            .float4(response.contrast, middle.red, middle.green, middle.blue),
            color(LookUniforms.Color(response.black)),
            color(LookUniforms.Color(response.white))
        )
    }

    static func overlays(_ model: LookRenderModel) -> Shader {
        let uniforms = LookUniforms(model)
        return ShaderLibrary.rsOverlays(
            .boundingRect,
            color(uniforms.tint),
            color(uniforms.warm),
            .float4(uniforms.flash, uniforms.fade, uniforms.chroma, uniforms.scan),
            .float4(uniforms.vignette, uniforms.grain, uniforms.grainSize, uniforms.grainColor),
            .float2(uniforms.leak, uniforms.leakOpacity),
            .float4(uniforms.solarise, uniforms.tone, uniforms.toneOpacity, 0)
        )
    }

    static func adjust(brightness: Double, contrast: Double) -> Shader {
        ShaderLibrary.rsAdjust(.float(brightness), .float(contrast))
    }

    private static func color(_ color: LookUniforms.Color) -> Shader.Argument {
        .float4(color.red, color.green, color.blue, color.opacity)
    }
}
