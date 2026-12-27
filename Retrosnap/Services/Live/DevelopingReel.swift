import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import SwiftUI

/// A short film of a print coming up in the tray, for sharing: blank paper under the red light, the picture
/// arriving, then the white light going on over the finished print.
nonisolated enum DevelopingReel {
    /// Upright 9:16, the shape stories and reels are watched in.
    static let size = CGSize(width: 720, height: 1280)
    static let frameRate: Int32 = 30
    static let seconds = 6.0
    /// The widest a photo is drawn in the film, so its look is put on a copy no larger than that.
    static let pictureWidth = 720.0

    /// What a frame shows at one moment, each from 0 to 1.
    struct Moment: Hashable, Sendable {
        /// How much of the picture has come up on the paper.
        var emergence: Double
        /// How far the white light has come on.
        var light: Double
        /// How much of the caption can be read.
        var caption: Double
    }

    /// The paper waits blank, the picture comes up over three seconds, the light goes on, and the caption follows.
    static func moment(at time: Double) -> Moment {
        func ramp(from start: Double, to end: Double) -> Double {
            let t = min(1, max(0, (time - start) / (end - start)))
            return t * t * (3 - 2 * t)
        }
        return Moment(
            emergence: ramp(from: 0.6, to: 3.6), light: ramp(from: 3.6, to: 4.3), caption: ramp(from: 4.5, to: 5.1)
        )
    }

    /// The sheet of paper in the frame, counted from the bottom-left corner as Core Image does.
    /// An Instant print is its own sheet; every other photo sits on 3:4 paper.
    static func sheet(isFramed: Bool) -> CGRect {
        let width = 520.0
        let height = isFramed ? (width * InstantPrint.size.height / InstantPrint.size.width).rounded() : (width * 4 / 3).rounded()
        return CGRect(x: (size.width - width) / 2, y: (700 - height / 2).rounded(), width: width, height: height)
    }

    /// Where the picture goes on that sheet: all of it for an Instant print, inside a white edge otherwise.
    static func pictureBox(isFramed: Bool) -> CGRect {
        isFramed ? sheet(isFramed: true) : sheet(isFramed: false).insetBy(dx: 17, dy: 17)
    }

    /// A copy of the original no wider than the film shows it, on whole pixels with its corner at zero.
    static func shrunk(_ original: CIImage) -> CIImage {
        let scale = pictureWidth / original.extent.width
        guard scale < 1 else { return original }
        let filter = CIFilter.lanczosScaleTransform()
        filter.inputImage = original
        filter.scale = Float(scale)
        filter.aspectRatio = 1
        guard let small = filter.outputImage else { return original }
        let whole = CGRect(
            x: 0, y: 0, width: small.extent.width.rounded(.down), height: small.extent.height.rounded(.down)
        )
        return small
            .transformed(by: CGAffineTransform(translationX: -small.extent.minX, y: -small.extent.minY))
            .cropped(to: whole)
    }

    /// The words under the print, drawn once. This is a SwiftUI drawing, so it is made on the main actor.
    @MainActor
    static func caption(film: String) -> CIImage? {
        let words = VStack(spacing: 6) {
            Text("Developed by hand")
                .font(.system(size: 22, weight: .heavy, design: .serif))
            Text("RETROSNAP  ·  \(film.uppercased())")
                .font(RSFont.engraved(11))
                .kerning(2)
                .opacity(0.7)
        }
        .foregroundStyle(RSColor.paper)
        .frame(width: 340, height: 64)
        let renderer = ImageRenderer(content: words)
        renderer.scale = 2
        guard let drawn = renderer.cgImage else { return nil }
        let image = CIImage(cgImage: drawn)
        return image.transformed(by: CGAffineTransform(
            translationX: ((size.width - image.extent.width) / 2).rounded(), y: 150
        ))
    }

    /// Everything a frame is built from. Each part is drawn once and only mixed from frame to frame.
    struct Parts: @unchecked Sendable {
        /// The finished print, in its place on the sheet.
        let picture: CIImage
        let sheet: CGRect
        let caption: CIImage?
        let tray: CIImage
        /// The room under the red light, and with the white light on.
        let darkroom: CIImage
        let room: CIImage

        /// The tray and the two rooms are shapes and gradients. They are drawn into pixels here, with the
        /// context the frames will be drawn with, so that no frame has to work them out again.
        init(picture: CIImage, isFramed: Bool, caption: CIImage?, context: CIContext) {
            self.picture = picture
            self.caption = caption
            sheet = DevelopingReel.sheet(isFramed: isFramed)
            let canvas = CGRect(origin: .zero, size: DevelopingReel.size)

            let rim = DevelopingReel.roundedRectangle(sheet.insetBy(dx: -40, dy: -34), radius: 36, hex: 0xC1B498)
            let well = DevelopingReel.roundedRectangle(sheet.insetBy(dx: -20, dy: -16), radius: 22, hex: 0x3B2F25)
            tray = DevelopingReel.pixels(of: well.composited(over: rim), in: rim.extent, with: context)

            let underTheLamp = DevelopingReel.lamp(opacity: 0.5).composited(over: CIImage(color: CIColor(hex: 0x120403)))
            darkroom = DevelopingReel.pixels(of: underTheLamp, in: canvas, with: context)
            let lit = DevelopingReel.lamp(opacity: 0.06).composited(over: CIImage(color: CIColor(hex: 0x0C1310)))
            room = DevelopingReel.pixels(of: lit, in: canvas, with: context)
        }
    }

    /// One frame of the film.
    static func frame(_ parts: Parts, at moment: Moment) -> CIImage {
        let canvas = CGRect(origin: .zero, size: size)
        let paper = CIImage(color: CIColor(hex: 0xFBF8F2)).cropped(to: parts.sheet)
        let print = parts.picture.composited(over: paper).cropped(to: parts.sheet)
        var onPaper = dissolve(from: paper, to: print, by: moment.emergence)

        // Lifted out, the print comes a little closer and tips, as it does in the app.
        if moment.light > 0 {
            let grow = 1 + 0.03 * moment.light
            let lift = CGAffineTransform(translationX: parts.sheet.midX, y: parts.sheet.midY)
                .rotated(by: 0.021 * moment.light)
                .scaledBy(x: grow, y: grow)
                .translatedBy(x: -parts.sheet.midX, y: -parts.sheet.midY)
            onPaper = onPaper.transformed(by: lift)
        }

        let bench = onPaper.composited(over: parts.tray)
        let lit = dissolve(from: safelit(bench), to: bench, by: moment.light)
        var shot = lit.composited(over: dissolve(from: parts.darkroom, to: parts.room, by: moment.light))
        if let caption = parts.caption, moment.caption > 0 {
            let faded = caption.applyingFilter(
                "CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: moment.caption)]
            )
            shot = faded.composited(over: shot)
        }
        return shot.cropped(to: canvas)
    }

    /// The parts of a photo's film. The look is drawn once here, into pixels; every frame after that only
    /// mixes pictures.
    /// - Parameters:
    ///   - original: The photo upright with its corner at zero, already as small as `shrunk` makes it.
    ///   - stamp: The date or tape text drawn at the photo's size.
    static func prepare(
        _ original: CIImage, model: LookRenderModel, layout: BakeLayout, stamp: CIImage?, caption: CIImage?,
        with renderer: LookRenderer
    ) throws -> Parts {
        let looked = renderer.picture(from: original, model: model, layout: layout, stamp: stamp)
        let box = pictureBox(isFramed: model.isFramed)
        let fill = max(box.width / looked.extent.width, box.height / looked.extent.height)
        let placed = looked
            .transformed(by: CGAffineTransform(translationX: -looked.extent.midX, y: -looked.extent.midY))
            .transformed(by: CGAffineTransform(scaleX: fill, y: fill))
            .transformed(by: CGAffineTransform(translationX: box.midX, y: box.midY))
            .cropped(to: box)
        guard let drawn = renderer.context.createCGImage(placed, from: box) else { throw CocoaError(.fileWriteUnknown) }
        let picture = CIImage(cgImage: drawn).transformed(by: CGAffineTransform(translationX: box.minX, y: box.minY))
        return Parts(picture: picture, isFramed: model.isFramed, caption: caption, context: renderer.context)
    }

    /// Draws the film into a movie file.
    @concurrent
    static func write(
        _ original: CIImage, model: LookRenderModel, layout: BakeLayout, stamp: CIImage?, caption: CIImage?,
        to file: URL, with renderer: LookRenderer
    ) async throws {
        let parts = try prepare(original, model: model, layout: layout, stamp: stamp, caption: caption, with: renderer)

        try? FileManager.default.removeItem(at: file)
        let width = Int(size.width)
        let height = Int(size.height)
        let writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        let canvas = CGRect(origin: .zero, size: size)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        let frameCount = Int(seconds * Double(frameRate))
        // The frame before, and the moment it shows.
        var shown: (moment: Moment, buffer: CVPixelBuffer)?
        for index in 0..<frameCount {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(5))
            }
            let isAppended = autoreleasepool { () -> Bool in
                let now = moment(at: Double(index) / Double(frameRate))
                let time = CMTime(value: CMTimeValue(index), timescale: frameRate)
                // While nothing moves (the blank paper waiting, the finished print held at the end) the frame
                // before is shown again instead of being drawn again. That is more than a quarter of the film.
                if let shown, shown.moment == now {
                    return adaptor.append(shown.buffer, withPresentationTime: time)
                }
                var buffer: CVPixelBuffer?
                guard let pool = adaptor.pixelBufferPool else { return false }
                CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
                guard let buffer else { return false }
                renderer.context.render(frame(parts, at: now), to: buffer, bounds: canvas, colorSpace: colorSpace)
                shown = (now, buffer)
                return adaptor.append(buffer, withPresentationTime: time)
            }
            guard isAppended else {
                writer.cancelWriting()
                throw writer.error ?? CocoaError(.fileWriteUnknown)
            }
        }
        input.markAsFinished()
        // The last frame is held for as long as every other one.
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frameCount), timescale: frameRate))
        await writer.finishWriting()
        if let error = writer.error {
            throw error
        }
    }

    // MARK: Drawing

    private static func dissolve(from start: CIImage, to end: CIImage, by amount: Double) -> CIImage {
        guard amount > 0 else { return start }
        guard amount < 1 else { return end }
        let filter = CIFilter.dissolveTransition()
        filter.inputImage = start
        filter.targetImage = end
        filter.time = Float(amount)
        return filter.outputImage ?? end
    }

    /// Everything as the red light shows it: no colour of its own, only how bright it is.
    private static func safelit(_ image: CIImage) -> CIImage {
        let light = rgbComponents(hex: 0xFF5A3C)
        func row(_ strength: Double) -> CIVector {
            CIVector(x: 0.2126 * strength, y: 0.7152 * strength, z: 0.0722 * strength, w: 0)
        }
        return image.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": row(light.red), "inputGVector": row(light.green), "inputBVector": row(light.blue),
        ])
    }

    /// A picture as pixels, in the same place. The picture itself is kept if it cannot be drawn.
    private static func pixels(of image: CIImage, in rect: CGRect, with context: CIContext) -> CIImage {
        let whole = rect.integral
        guard let drawn = context.createCGImage(image, from: whole) else { return image.cropped(to: rect) }
        return CIImage(cgImage: drawn).transformed(by: CGAffineTransform(translationX: whole.minX, y: whole.minY))
    }

    private static func roundedRectangle(_ rect: CGRect, radius: Double, hex: UInt32) -> CIImage {
        let generator = CIFilter.roundedRectangleGenerator()
        generator.extent = rect
        generator.radius = Float(radius)
        generator.color = CIColor(hex: hex)
        return (generator.outputImage ?? CIImage.empty()).cropped(to: rect)
    }

    /// The red lamp above the bench: a glow falling off from the top of the frame.
    private static func lamp(opacity: Double) -> CIImage {
        let light = rgbComponents(hex: 0xFF3B1F)
        let glow = CIFilter.radialGradient()
        glow.center = CGPoint(x: size.width / 2, y: size.height * 0.98)
        glow.radius0 = 0
        glow.radius1 = Float(size.height * 0.62)
        glow.color0 = CIColor(red: light.red, green: light.green, blue: light.blue, alpha: opacity)
        glow.color1 = CIColor(red: light.red, green: light.green, blue: light.blue, alpha: 0)
        return glow.outputImage ?? CIImage.empty()
    }
}
