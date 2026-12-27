import CoreImage
import Testing
@testable import Retrosnap

/// The look as Core Image draws it for files. Expected colours are worked out from the formulas in
/// `RetroLook.metal`, on a flat picture so that only the maths is under test: a flat picture's glow is
/// flat too, and its middle is far from the vignette.
@MainActor
struct LookRendererTests {
    private let renderer: LookRenderer
    /// 30 x 40 points at one pixel per point, in the fixtures' orange.
    private let orange = CIImage.flat(red: 200.0 / 255, green: 120.0 / 255, blue: 40.0 / 255, width: 30, height: 40)

    init() throws {
        renderer = try LookRenderer()
    }

    private func model(_ camera: CameraStyle, _ adjustments: PhotoAdjustments) -> LookRenderModel {
        LookRenderModel(camera: camera, adjustments: adjustments, framed: false, stampEnabled: false)
    }

    private func centre(_ image: CIImage) -> Pixel {
        renderer.context.pixel(of: image, x: Int(image.extent.width) / 2, y: Int(image.extent.height) / 2)
    }

    @Test(arguments: CameraStyle.allCases)
    func theOriginalComesThroughUntouched(camera: CameraStyle) {
        let image = renderer.render(orange, model: model(camera, .original), scale: 1)
        #expect(centre(image).isClose(to: Pixel(red: 200, green: 120, blue: 40), tolerance: 1))
        #expect(renderer.context.pixel(of: image, x: 0, y: 0).isClose(to: Pixel(red: 200, green: 120, blue: 40), tolerance: 1))
    }

    @Test func filmDevelopsThePictureThenTintsIt() {
        let noGrain = PhotoAdjustments(intensity: 100, grain: 0)
        let image = renderer.render(orange, model: model(.film, noGrain), scale: 1)
        #expect(centre(image).isClose(to: Self.filmOrange))
    }

    @Test func effectStrengthBlendsTheLookWithTheOriginal() {
        let half = PhotoAdjustments(intensity: 50, grain: 0)
        let image = renderer.render(orange, model: model(.film, half), scale: 1)
        #expect(centre(image).isClose(to: Pixel(red: 219, green: 123, blue: 37)))
    }

    /// The fixtures' orange as the 35mm film prints it, with no grain.
    static let filmOrange = Pixel(red: 237, green: 125, blue: 34)

    // MARK: The film's response

    @Test func aFilmNeverPrintsPureBlackAndItsWhiteIsItsPaper() {
        let noGrain = PhotoAdjustments(intensity: 100, grain: 0)
        let black = CIImage.flat(red: 0, green: 0, blue: 0, width: 30, height: 40)
        let white = CIImage.flat(red: 1, green: 1, blue: 1, width: 30, height: 40)
        // 35mm: a little blue left in the shadows, and warm paper.
        let shadow = centre(renderer.render(black, model: model(.film, noGrain), scale: 1))
        #expect(shadow.isClose(to: Pixel(red: 9, green: 12, blue: 18)))
        let light = centre(renderer.render(white, model: model(.film, noGrain), scale: 1))
        #expect(light.isClose(to: Pixel(red: 255, green: 249, blue: 232)))
        // A tintype has no white brighter than dull metal, and an instant print's black is milky.
        #expect(centre(renderer.render(white, model: model(.tintype, noGrain), scale: 1)).red < 230)
        #expect(centre(renderer.render(black, model: model(.instant, noGrain), scale: 1)).blue > 25)
    }

    @Test func aPlateSeesBlueAndARedFilterSeesRed() {
        let noGrain = PhotoAdjustments(intensity: 100, grain: 0)
        let red = CIImage.flat(red: 0.8, green: 0.2, blue: 0.2, width: 30, height: 40)
        let blue = CIImage.flat(red: 0.2, green: 0.2, blue: 0.8, width: 30, height: 40)
        func brightness(_ picture: CIImage, _ camera: CameraStyle) -> Int {
            centre(renderer.render(picture, model: model(camera, noGrain), scale: 1)).green
        }
        #expect(brightness(blue, .tintype) > brightness(red, .tintype) + 30)
        #expect(brightness(red, .nocturne) > brightness(blue, .nocturne) + 30)
    }

    @Test func lightSpreadsFromALampIntoTheDarkBesideItAndIsRed() {
        // A white square in the dark, 60 points wide in the middle of a 300 x 400 picture.
        let dark = CIImage.flat(red: 0, green: 0, blue: 0, width: 300, height: 400)
        let lamp = CIImage(color: CIColor(red: 1, green: 1, blue: 1)).cropped(to: CGRect(x: 120, y: 170, width: 60, height: 60))
        let noGrain = PhotoAdjustments(intensity: 100, grain: 0)
        let image = renderer.render(lamp.composited(over: dark), model: model(.nightBus, noGrain), scale: 1)
        // Three points outside the square's left edge, and well away from it on the same row.
        let beside = renderer.context.pixel(of: image, x: 117, y: 200)
        let away = renderer.context.pixel(of: image, x: 60, y: 200)
        #expect(beside.red > away.red + 20)
        #expect(beside.red - away.red > beside.blue - away.blue + 15)
    }

    // MARK: Grain

    private func reds(_ image: CIImage, in region: CGRect? = nil) -> [Int] {
        renderer.context.pixels(of: image, in: region ?? image.extent).map(\.red)
    }

    @Test func grainShowsMostInTheMidTones() {
        func spread(_ level: Double) -> Int {
            let flat = CIImage.flat(red: level, green: level, blue: level, width: 120, height: 120)
            let looked = renderer.render(flat, model: model(.nocturne, PhotoAdjustments(intensity: 100, grain: 100)), scale: 1)
            // The middle of the picture, where the vignette has not begun.
            let levels = reds(looked, in: CGRect(x: 40, y: 40, width: 40, height: 40))
            return (levels.max() ?? 0) - (levels.min() ?? 0)
        }
        #expect(spread(0.5) > 40)
        #expect(spread(0.5) > spread(0.97) * 2)
    }

    @Test func everyFrameOfAClipHasGrainOfItsOwn() {
        let grey = CIImage.flat(red: 0.5, green: 0.5, blue: 0.5, width: 40, height: 40)
        let grainy = model(.nocturne, PhotoAdjustments(intensity: 100, grain: 100))
        let first = reds(renderer.render(grey, model: grainy, scale: 1, frame: 0))
        let again = reds(renderer.render(grey, model: grainy, scale: 1, frame: 0))
        let second = reds(renderer.render(grey, model: grainy, scale: 1, frame: 1))
        #expect(first == again)
        #expect(first != second)
    }

    @Test func lightAndContrastAreTheCSSFilters() {
        let grey = CIImage.flat(red: 0.4, green: 0.4, blue: 0.4, width: 30, height: 40)
        let edited = PhotoAdjustments(intensity: 0, grain: 0, exposure: 20, contrast: 50)
        let image = renderer.render(grey, model: model(.film, edited), scale: 1)
        #expect(centre(image).isClose(to: Pixel(red: 120, green: 120, blue: 120), tolerance: 1))
    }

    @Test func warmthIsASoftLightWash() {
        let grey = CIImage.flat(red: 0.5, green: 0.5, blue: 0.5, width: 30, height: 40)
        let warm = PhotoAdjustments(intensity: 0, grain: 0, warmth: 50)
        let image = renderer.render(grey, model: model(.film, warm), scale: 1)
        #expect(centre(image).isClose(to: Pixel(red: 154, green: 130, blue: 96), tolerance: 1))
    }

    @Test func theFlashSitsAboveTheMiddleAsOnScreen() {
        // Core Image counts rows from the bottom, the look from the top: the flash is centred 42% down.
        let grey = CIImage.flat(red: 0.5, green: 0.5, blue: 0.5, width: 30, height: 100)
        let image = renderer.render(grey, model: model(.disposable, PhotoAdjustments(intensity: 100, grain: 0)), scale: 1)
        let upper = renderer.context.pixel(of: image, x: 15, y: 30)
        let lower = renderer.context.pixel(of: image, x: 15, y: 70)
        #expect(upper.red > lower.red + 4)
    }

    @Test func theVignetteDarkensTheCorners() {
        let image = renderer.render(orange, model: model(.film, PhotoAdjustments(intensity: 100, grain: 0)), scale: 1)
        #expect(renderer.context.pixel(of: image, x: 0, y: 0).red < centre(image).red - 40)
    }

    @Test func theLookKeepsItsSizeOnABiggerPicture() {
        // At 3 pixels per point the centre is still far from the vignette, exactly as at 1.
        let big = CIImage.flat(red: 200.0 / 255, green: 120.0 / 255, blue: 40.0 / 255, width: 90, height: 120)
        let image = renderer.render(big, model: model(.film, PhotoAdjustments(intensity: 100, grain: 0)), scale: 3)
        #expect(image.extent == big.extent)
        #expect(centre(image).isClose(to: Self.filmOrange))
        let small = renderer.render(orange, model: model(.film, PhotoAdjustments(intensity: 100, grain: 0)), scale: 1)
        #expect(renderer.context.pixel(of: image, x: 1, y: 1).isClose(to: renderer.context.pixel(of: small, x: 0, y: 0), tolerance: 6))
    }

    @Test(arguments: CameraStyle.allCases)
    func everyCameraChangesThePicture(camera: CameraStyle) {
        let image = renderer.render(orange, model: model(camera, .neutral), scale: 1)
        #expect(image.extent == orange.extent)
        #expect(!centre(image).isClose(to: Pixel(red: 200, green: 120, blue: 40), tolerance: 3))
    }

    @Test func theStampGoesUnderLightAndContrast() {
        let black = CIImage.flat(red: 0, green: 0, blue: 0, width: 30, height: 40)
        let stamp = CIImage.flat(red: 0.4, green: 0.4, blue: 0.4, width: 30, height: 40)
        let edited = PhotoAdjustments(intensity: 0, grain: 0, exposure: 20, contrast: 50)
        let image = renderer.render(black, model: model(.film, edited), scale: 1, stamp: stamp)
        #expect(centre(image).isClose(to: Pixel(red: 120, green: 120, blue: 120), tolerance: 1))
    }

    @Test(arguments: PhotoAdjustments.leaks)
    func aLightLeakBrightensPartOfThePictureOnly(leak: Int) {
        let grey = CIImage.flat(red: 0.3, green: 0.3, blue: 0.3, width: 60, height: 80)
        let clean = PhotoAdjustments(intensity: 100, grain: 0)
        let leaked = PhotoAdjustments(intensity: 100, grain: 0, leak: leak)
        let before = renderer.render(grey, model: model(.digicam, clean), scale: 1)
        let after = renderer.render(grey, model: model(.digicam, leaked), scale: 1)
        let everywhere = renderer.context.pixels(of: before, in: grey.extent)
        let changes = zip(everywhere, renderer.context.pixels(of: after, in: grey.extent)).map { $1.red - $0.red }
        #expect((changes.max() ?? 0) > 60)
        #expect((changes.min() ?? 1) == 0)
    }

    // MARK: Darkroom craft

    private let clean = PhotoAdjustments(intensity: 100, grain: 0)

    @Test func aRubbedPlaceIsDarkerAndTheRestIsLeftAlone() {
        let grey = CIImage.flat(red: 0.6, green: 0.6, blue: 0.6, width: 60, height: 80)
        var rubbed = clean
        rubbed.burns = [Burn(x: 0.25, y: 0.25, amount: 1)]
        let before = renderer.render(grey, model: model(.digicam, clean), scale: 1)
        let after = renderer.render(grey, model: model(.digicam, rubbed), scale: 1)
        // A quarter of the way in from the top-left corner, where it was rubbed.
        #expect(renderer.context.pixel(of: after, x: 15, y: 20).red < renderer.context.pixel(of: before, x: 15, y: 20).red - 25)
        let far = renderer.context.pixel(of: before, x: 55, y: 75)
        #expect(renderer.context.pixel(of: after, x: 55, y: 75).isClose(to: far, tolerance: 1))
    }

    @Test func solarisingTurnsTheHighlightsDark() {
        let pale = CIImage.flat(red: 0.95, green: 0.95, blue: 0.95, width: 30, height: 40)
        var turned = clean
        turned.solarise = 100
        let before = centre(renderer.render(pale, model: model(.nocturne, clean), scale: 1))
        let after = centre(renderer.render(pale, model: model(.nocturne, turned), scale: 1))
        #expect(before.red > 230)
        #expect(after.red < before.red - 100)
    }

    @Test func solarisingLeavesTheShadowsWhereTheyWere() {
        let dark = CIImage.flat(red: 0.04, green: 0.04, blue: 0.04, width: 30, height: 40)
        var turned = clean
        turned.solarise = 100
        let before = centre(renderer.render(dark, model: model(.digicam, clean), scale: 1))
        let after = centre(renderer.render(dark, model: model(.digicam, turned), scale: 1))
        #expect(abs(after.red - before.red) < 40)
    }

    @Test(arguments: PrintTone.baths)
    func aToningBathGivesThePrintItsColour(tone: PrintTone) {
        let grey = CIImage.flat(red: 0.5, green: 0.5, blue: 0.5, width: 30, height: 40)
        var toned = clean
        toned.tone = tone
        let plain = centre(renderer.render(grey, model: model(.nocturne, clean), scale: 1))
        let pixel = centre(renderer.render(grey, model: model(.nocturne, toned), scale: 1))
        // A plain black-and-white print is all but neutral: its paper is a touch warm.
        #expect(abs(plain.red - plain.blue) <= 3)
        switch tone {
        case .sepia, .copper: #expect(pixel.red > pixel.blue + 20)
        case .selenium: #expect(pixel.red > pixel.green + 8)
        case .gold: #expect(pixel.blue > pixel.red)
        case .iron: #expect(pixel.blue > pixel.red + 20)
        case .none: break
        }
    }

    // MARK: The saved picture

    @Test func aPhotoIsSavedWholeAtItsOwnSize() {
        let layout = BakeLayout(source: orange.extent.size, isFramed: false)
        let image = renderer.picture(from: orange, model: model(.film, .neutral), layout: layout, stamp: nil)
        #expect(image.extent == orange.extent)
    }

    @Test func anInstantPhotoIsSavedAsAFramedPrint() {
        let source = CIImage.flat(red: 0.2, green: 0.3, blue: 0.4, width: 300, height: 400)
        let framed = LookRenderModel(camera: .instant, adjustments: .neutral, framed: true, stampEnabled: true)
        let layout = BakeLayout(source: source.extent.size, isFramed: true)
        let image = renderer.picture(from: source, model: framed, layout: layout, stamp: nil)

        #expect(image.extent.size == layout.canvas)
        let paper = Pixel(red: 0xF7, green: 0xF3, blue: 0xEC)
        #expect(renderer.context.pixel(of: image, x: 2, y: 2).isClose(to: paper, tolerance: 1))
        #expect(renderer.context.pixel(of: image, x: 2, y: Int(layout.canvas.height) - 3).isClose(to: paper, tolerance: 1))
        #expect(!centre(image).isClose(to: paper, tolerance: 20))
    }
}
