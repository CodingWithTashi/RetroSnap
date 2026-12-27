import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import ImageIO

/// Draws a camera's look with Core Image, for the files and video frames that leave the app.
/// It runs the Metal functions `PhotoLookView` runs on screen, layer for layer in the same order.
/// The kernels and the context never change once made, so one renderer serves every thread.
nonisolated final class LookRenderer: @unchecked Sendable {
    enum Failure: Error {
        case missingShaderLibrary
    }

    /// Works in gamma-encoded sRGB like the screen and the design's CSS, not in Core Image's linear default.
    let context: CIContext
    private let colorSpace: CGColorSpace
    private let glowSource: CIColorKernel
    private let develop: CIColorKernel
    private let overlays: CIColorKernel
    private let adjust: CIColorKernel

    init() throws {
        guard let url = Bundle.main.url(forResource: "default", withExtension: "metallib"),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        else { throw Failure.missingShaderLibrary }
        let library = try Data(contentsOf: url)
        glowSource = try CIColorKernel(functionName: "rsGlowSourceKernel", fromMetalLibraryData: library)
        develop = try CIColorKernel(functionName: "rsDevelopKernel", fromMetalLibraryData: library)
        overlays = try CIColorKernel(functionName: "rsOverlaysKernel", fromMetalLibraryData: library)
        adjust = try CIColorKernel(functionName: "rsAdjustKernel", fromMetalLibraryData: library)
        context = CIContext(options: [.workingColorSpace: colorSpace, .cacheIntermediates: false])
        self.colorSpace = colorSpace
    }

    /// The picture as a JPEG, with whatever metadata it carries.
    func jpeg(_ picture: CIImage, quality: Double) -> Data? {
        context.jpegRepresentation(
            of: picture, colorSpace: colorSpace,
            options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): quality]
        )
    }

    /// The photo with its look: the picture as the film develops it, at the effect strength over the plain
    /// one, then the tint/flash/fade/bleed/scanline/vignette/warmth/grain layers, the places rubbed darker,
    /// the stamp, then Light and Contrast.
    /// - Parameters:
    ///   - photo: The picture upright, with its bottom-left corner at zero.
    ///   - scale: Pixels per point.
    ///   - stamp: The date or tape text already drawn at the photo's size.
    ///   - frame: Which frame of a clip this is, so that every frame has grain of its own. 0 for a photo.
    func render(
        _ photo: CIImage, model: LookRenderModel, scale: CGFloat, stamp: CIImage? = nil, frame: Int = 0
    ) -> CIImage {
        let extent = photo.extent
        let uniforms = LookUniforms(model)
        var image = photo

        if model.lookOpacity > 0 {
            let picture = developed(photo, uniforms: uniforms, softness: model.blurRadius * scale)
            image = model.lookOpacity < 1 ? Self.blend(picture, over: photo, opacity: model.lookOpacity) : picture
        }

        image = overlays.apply(extent: extent, arguments: [
            image,
            CIVector(x: extent.width / scale, y: extent.height / scale),
            scale,
            Self.vector(uniforms.tint),
            Self.vector(uniforms.warm),
            CIVector(x: uniforms.flash, y: uniforms.fade, z: uniforms.chroma, w: uniforms.scan),
            CIVector(x: uniforms.vignette, y: uniforms.grain, z: uniforms.grainSize, w: uniforms.grainColor),
            CIVector(x: uniforms.leak, y: uniforms.leakOpacity),
            CIVector(x: uniforms.solarise, y: uniforms.tone, z: uniforms.toneOpacity, w: CGFloat(frame)),
        ]) ?? image
        image = Self.burned(image, burns: model.burns, opacity: model.burnOpacity)

        if let stamp {
            image = stamp.composited(over: image).cropped(to: extent)
        }
        if model.needsAdjustmentPass {
            image = adjust.apply(extent: extent, arguments: [image, uniforms.brightness, uniforms.contrast]) ?? image
        }
        return image
    }

    /// The picture as the film takes it and develops it: softened by the lens, with the light from its
    /// brightest places blurred and screened over it, then put through the film's colour balance and curve.
    /// - Parameter softness: The lens blur in pixels.
    private func developed(_ photo: CIImage, uniforms: LookUniforms, softness: Double) -> CIImage {
        let extent = photo.extent
        var exposed = photo
        if softness > 0 {
            exposed = Self.blurred(photo, sigma: softness)
        }
        if uniforms.glow.opacity > 0,
           let light = glowSource.apply(extent: extent, arguments: [photo, Self.vector(uniforms.glow), uniforms.glowKnee]) {
            let screen = CIFilter.screenBlendMode()
            screen.inputImage = Self.blurred(light, sigma: uniforms.glowRadius * extent.width)
            screen.backgroundImage = exposed
            exposed = screen.outputImage?.cropped(to: extent) ?? exposed
        }
        let middle = uniforms.middle
        let balance: [Any] = uniforms.operations.map { CIVector(x: $0.kind, y: $0.amount) }
        let response: [Any] = [
            CIVector(x: uniforms.curve, y: middle.red, z: middle.green, w: middle.blue),
            Self.vector(uniforms.black),
            Self.vector(uniforms.white),
        ]
        return develop.apply(extent: extent, arguments: [exposed] + balance + response) ?? exposed
    }

    /// A Gaussian blur that keeps the picture's edges and size.
    private static func blurred(_ image: CIImage, sigma: Double) -> CIImage {
        image.clampedToExtent().applyingGaussianBlur(sigma: sigma).cropped(to: image.extent)
    }

    /// The whole picture as it is saved: the part of the original the layout uses, with its look,
    /// on paper wherever the layout leaves a margin: the Instant print's frame, or a print's border.
    func picture(
        from original: CIImage, model: LookRenderModel, layout: BakeLayout, stamp: CIImage?,
        paper: CIColor = CIColor(hex: RSColor.printFrameHex)
    ) -> CIImage {
        let photo = original
            .cropped(to: layout.crop.offsetBy(dx: original.extent.minX, dy: original.extent.minY))
            .transformed(by: CGAffineTransform(
                translationX: -original.extent.minX - layout.crop.minX, y: -original.extent.minY - layout.crop.minY
            ))
        let looked = render(photo, model: model, scale: layout.scale, stamp: stamp)
        guard layout.canvas != layout.crop.size else { return looked }
        let sheet = CIImage(color: paper).cropped(to: CGRect(origin: .zero, size: layout.canvas))
        return looked
            .transformed(by: CGAffineTransform(translationX: layout.photoOrigin.x, y: layout.photoOrigin.y))
            .composited(over: sheet)
    }

    /// The places rubbed darker in the tray: warm black, fading out from the middle of each.
    /// `PhotoLookView` draws the same gradients on screen.
    private static func burned(_ image: CIImage, burns: [Burn], opacity: Double) -> CIImage {
        guard opacity > 0 else { return image }
        let extent = image.extent
        let dark = rgbComponents(hex: Burn.hex)
        var image = image
        for burn in burns where burn.amount > 0 {
            let spot = CIFilter.radialGradient()
            // Core Image counts rows from the bottom; a burn counts them from the top.
            spot.center = CGPoint(x: extent.minX + burn.x * extent.width, y: extent.maxY - burn.y * extent.height)
            spot.radius0 = 0
            spot.radius1 = Float(Burn.radius * extent.width)
            spot.color0 = CIColor(
                red: dark.red, green: dark.green, blue: dark.blue, alpha: burn.amount * Burn.strength * opacity
            )
            spot.color1 = CIColor(red: dark.red, green: dark.green, blue: dark.blue, alpha: 0)
            guard let gradient = spot.outputImage else { continue }
            image = gradient.cropped(to: extent).composited(over: image)
        }
        return image
    }

    private static func blend(_ top: CIImage, over bottom: CIImage, opacity: Double) -> CIImage {
        let dissolve = CIFilter.dissolveTransition()
        dissolve.inputImage = bottom
        dissolve.targetImage = top
        dissolve.time = Float(opacity)
        return dissolve.outputImage?.cropped(to: bottom.extent) ?? top
    }

    private static func vector(_ color: LookUniforms.Color) -> CIVector {
        CIVector(x: color.red, y: color.green, z: color.blue, w: color.opacity)
    }
}

extension CIColor {
    /// An sRGB colour from a `0xRRGGBB` literal, as written in the design files.
    nonisolated convenience init(hex: UInt32) {
        let rgb = rgbComponents(hex: hex)
        self.init(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}
