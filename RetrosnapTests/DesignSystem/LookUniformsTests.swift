import Foundation
import Testing
@testable import Retrosnap

@MainActor
struct LookUniformsTests {

    private func uniforms(_ camera: CameraStyle, _ adjustments: PhotoAdjustments = .neutral) -> LookUniforms {
        LookUniforms(LookRenderModel(camera: camera, adjustments: adjustments, framed: false, stampEnabled: true))
    }

    @Test func filterStepsCarryTheShadersNumbering() {
        let operations = LookUniforms.operations([
            .sepia(0.34), .saturate(1.3), .contrast(1.06), .brightness(1.03), .hueRotate(degrees: -8),
        ])
        #expect(operations.map(\.kind) == [1, 2, 3, 4, 5])
        #expect(isClose(operations[0].amount, 0.34))
        #expect(isClose(operations[1].amount, 1.3))
        #expect(isClose(operations[2].amount, 1.06))
        #expect(isClose(operations[3].amount, 1.03))
        #expect(isClose(operations[4].amount, -8 * Double.pi / 180))

        let blackAndWhite = LookUniforms.operations([.blackAndWhite(sees: -0.4)])
        #expect(blackAndWhite[0].kind == 6)
        #expect(isClose(blackAndWhite[0].amount, -0.4))
    }

    @Test func aShorterChainIsPaddedToTheShadersFiveSteps() {
        let operations = LookUniforms.operations([.contrast(1.16), .saturate(0.86), .brightness(1.06)])
        #expect(operations.map(\.kind) == [3, 2, 4, 0, 0])
        #expect(operations.count == 5)
    }

    @Test(arguments: CameraStyle.allCases)
    func everyFilmsChainFitsTheShader(camera: CameraStyle) {
        #expect(camera.look.filters.count <= LookUniforms.operationCount)
        #expect(uniforms(camera).operations.count == LookUniforms.operationCount)
    }

    @Test func theFilmsCurveAndGlowReachTheShaderAsTheyAreWritten() {
        let look = CameraStyle.nightBus.look
        let night = uniforms(.nightBus)
        #expect(isClose(night.curve, look.response.contrast))
        #expect(isClose(night.middle.red, look.response.middle.red))
        #expect(isClose(night.middle.blue, look.response.middle.blue))
        #expect(isClose(night.black.green, look.response.black.green))
        #expect(isClose(night.white.blue, look.response.white.blue))
        #expect(isClose(night.glow.red, look.glow.color.red))
        #expect(isClose(night.glow.opacity, look.glow.amount))
        #expect(isClose(night.glowKnee, look.glow.knee))
        #expect(isClose(night.glowRadius, look.glow.radius))
        #expect(isClose(night.grainSize, look.grainSize))
        #expect(isClose(night.grainColor, look.grainColor))
    }

    @Test func coloursAreRawSRGBWithTheirOpacity() {
        let tint = uniforms(.film).tint
        #expect(isClose(tint.red, 1))
        #expect(isClose(tint.green, 154.0 / 255))
        #expect(isClose(tint.blue, 46.0 / 255))
        #expect(isClose(tint.opacity, CameraStyle.film.look.tint))

        var warm = PhotoAdjustments.neutral
        warm.warmth = -30
        let wash = uniforms(.film, warm).warm
        #expect(isClose(wash.red, 47.0 / 255))
        #expect(isClose(wash.blue, 1))
        #expect(isClose(wash.opacity, 0.3))
    }

    @Test func layerStrengthsComeFromTheRenderModel() {
        let look = CameraStyle.camcorder.look
        let camcorder = uniforms(.camcorder)
        #expect(isClose(camcorder.flash, 0))
        #expect(isClose(camcorder.fade, look.fade))
        #expect(isClose(camcorder.chroma, 0.5))
        #expect(isClose(camcorder.scan, 0.4))
        #expect(isClose(camcorder.vignette, look.vignette))
        #expect(isClose(camcorder.grain, look.grain))

        var edited = PhotoAdjustments.neutral
        edited.exposure = 20
        edited.contrast = -10
        let light = uniforms(.film, edited)
        #expect(isClose(light.brightness, 1.2))
        #expect(isClose(light.contrast, 0.9))
    }
}
