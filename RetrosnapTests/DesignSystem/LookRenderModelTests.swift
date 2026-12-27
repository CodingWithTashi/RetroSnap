import Testing
@testable import Retrosnap

@MainActor
struct LookRenderModelTests {

    private func model(
        _ camera: CameraStyle,
        _ adjustments: PhotoAdjustments = .neutral,
        framed: Bool = false,
        stamp: Bool = true
    ) -> LookRenderModel {
        LookRenderModel(camera: camera, adjustments: adjustments, framed: framed, stampEnabled: stamp)
    }

    @Test func darkroomCraftFadesWithTheEffect() {
        var crafted = PhotoAdjustments(intensity: 50, grain: 0)
        crafted.solarise = 80
        crafted.tone = .sepia
        crafted.burns = [Burn(x: 0.5, y: 0.5, amount: 1)]
        let m = model(.film, crafted)
        #expect(isClose(m.solarise, 0.4))
        #expect(isClose(m.toneOpacity, LookRenderModel.toneStrength / 2))
        #expect(isClose(m.burnOpacity, 0.5))
        #expect(m.tone == .sepia)
        #expect(m.burns == crafted.burns)

        let uniforms = LookUniforms(m)
        #expect(isClose(uniforms.solarise, 0.4))
        #expect(uniforms.tone == 1)
        #expect(isClose(uniforms.toneOpacity, 0.46))

        let plain = model(.film)
        #expect(plain.solarise == 0 && plain.toneOpacity == 0 && plain.burnOpacity == 0)
        #expect(LookUniforms(plain).tone == 0)
    }

    @Test func filmAtFullEffectUsesItsRecipeAsWritten() {
        let look = CameraStyle.film.look
        let m = model(.film)
        #expect(isClose(m.lookOpacity, 1))
        #expect(isClose(m.tintOpacity, look.tint))
        #expect(isClose(m.flashOpacity, 0))
        #expect(isClose(m.fadeOpacity, 0))
        #expect(isClose(m.chromaOpacity, 0))
        #expect(isClose(m.scanOpacity, 0))
        #expect(isClose(m.vignetteOpacity, look.vignette))
        #expect(isClose(m.grainOpacity, look.grain))
        #expect(m.filters == look.filters)
        #expect(m.response == look.response)
        #expect(m.glow == look.glow)
        #expect(isClose(m.grainSize, look.grainSize))
        #expect(isClose(m.grainColor, look.grainColor))
        #expect(isClose(m.brightness, 1))
        #expect(isClose(m.contrast, 1))
        #expect(isClose(m.warmOpacity, 0))
        #expect(m.stamp == .date)
    }

    @Test func camcorderCarriesChromaScanlinesAndBlur() {
        let m = model(.camcorder)
        #expect(isClose(m.chromaOpacity, 0.5))
        #expect(isClose(m.scanOpacity, 0.4))
        #expect(m.blurRadius > 0.5)
        #expect(m.stamp == .vhs)
    }

    @Test func effectStrengthScalesEveryLookLayer() {
        var adjustments = PhotoAdjustments.neutral
        adjustments.intensity = 50
        let look = CameraStyle.disposable.look
        let m = model(.disposable, adjustments)
        #expect(isClose(m.lookOpacity, 0.5))
        #expect(isClose(m.tintOpacity, look.tint / 2))
        #expect(isClose(m.flashOpacity, 0.35))
        #expect(isClose(m.vignetteOpacity, look.vignette / 2))
        // The curve and the glow are in the developed picture, which the effect strength fades in whole.
        #expect(m.response == look.response)
        #expect(m.glow == look.glow)
    }

    // MARK: The recipes

    @Test(arguments: CameraStyle.allCases)
    func everyFilmPrintsBetweenABlackAndAWhiteItCanReach(camera: CameraStyle) {
        let response = camera.look.response
        #expect(response.contrast > 0.5 && response.contrast < 2)
        for (dark, light) in [
            (response.black.red, response.white.red), (response.black.green, response.white.green),
            (response.black.blue, response.white.blue),
        ] {
            #expect(dark >= 0 && light <= 1)
            #expect(light - dark > 0.3)
        }
        for level in [response.middle.red, response.middle.green, response.middle.blue] {
            #expect(level > 0.2 && level < 0.9)
        }
    }

    @Test(arguments: CameraStyle.allCases)
    func aGlowHasSomewhereToStartAndSomewhereToGo(camera: CameraStyle) {
        let glow = camera.look.glow
        guard glow.amount > 0 else { return }
        #expect(glow.amount <= 1)
        #expect(glow.knee > 0.4 && glow.knee < 1)
        #expect(glow.radius > 0 && glow.radius < 0.06)
    }

    @Test(arguments: [CameraStyle.nocturne, .tintype, .blueprint, .ember])
    func aFilmWithOneColourOfSilverHasNoColourInItsGrain(camera: CameraStyle) {
        let look = camera.look
        #expect(look.grainColor == 0)
        let isBlackAndWhite = look.filters.contains { filter in
            if case .blackAndWhite = filter { return true }
            return false
        }
        #expect(isBlackAndWhite)
    }

    @Test func grainFollowsTheSliderAndFadesWithTheEffect() {
        let grain = CameraStyle.film.look.grain
        var heavy = PhotoAdjustments.neutral
        heavy.grain = 100
        #expect(isClose(model(.film, heavy).grainOpacity, grain * 2))

        var none = PhotoAdjustments.neutral
        none.grain = 0
        #expect(isClose(model(.film, none).grainOpacity, 0))

        var faded = PhotoAdjustments.neutral
        faded.intensity = 0
        #expect(isClose(model(.film, faded).grainOpacity, grain * 0.4))
    }

    @Test func grainOpacityNeverExceedsOne() {
        var adjustments = PhotoAdjustments.neutral
        adjustments.grain = 100
        // Disposable: 0.42 * 2 = 0.84, still below the cap; the cap guards future looks.
        #expect(model(.disposable, adjustments).grainOpacity <= 1)
    }

    @Test func lightAndContrastBecomeMultipliers() {
        var adjustments = PhotoAdjustments.neutral
        adjustments.exposure = 10
        adjustments.contrast = -20
        let m = model(.film, adjustments)
        #expect(isClose(m.brightness, 1.1))
        #expect(isClose(m.contrast, 0.8))
        #expect(m.needsAdjustmentPass)
        #expect(!model(.film).needsAdjustmentPass)
    }

    @Test func warmthPicksOrangeOrBlue() {
        var warm = PhotoAdjustments.neutral
        warm.warmth = 18
        #expect(model(.film, warm).warmHex == 0xFF8A00)
        #expect(isClose(model(.film, warm).warmOpacity, 0.18))

        var cool = PhotoAdjustments.neutral
        cool.warmth = -20
        #expect(model(.film, cool).warmHex == 0x2F6BFF)
        #expect(isClose(model(.film, cool).warmOpacity, 0.2))
    }

    @Test(arguments: [
        (CameraStyle.film, LookStamp.date),
        (.disposable, .date),
        (.instant, .none),
        (.digicam, .date),
        (.camcorder, .vhs),
    ])
    func stampKindPerCamera(camera: CameraStyle, expected: LookStamp) {
        #expect(model(camera).stamp == expected)
    }

    @Test func stampIsHiddenWhenNotRequested() {
        #expect(model(.film, stamp: false).stamp == .none)
    }

    @Test func stampDisappearsOnceTheEffectIsMostlyOff() {
        var adjustments = PhotoAdjustments.neutral
        adjustments.intensity = 30
        #expect(model(.film, adjustments).stamp == .none)
        adjustments.intensity = 31
        #expect(model(.film, adjustments).stamp == .date)
    }

    @Test func onlyInstantGetsTheWhiteFrame() {
        #expect(model(.instant, framed: true).isFramed)
        #expect(!model(.instant, framed: false).isFramed)
        #expect(!model(.film, framed: true).isFramed)
    }

    @Test func originalComparisonShowsThePlainPhoto() {
        let m = model(.film, .original)
        #expect(isClose(m.lookOpacity, 0))
        #expect(isClose(m.grainOpacity, 0))
        #expect(isClose(m.tintOpacity, 0))
        #expect(m.stamp == .none)
    }
}
