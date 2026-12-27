import SwiftUI

/// Draws a photo through a camera's look: the plain image, over it at the effect strength the picture
/// as the film develops it (softened by the lens, glowing round its brightest places, then put through
/// the film's colour balance and curve), then the tint/flash/fade/bleed/scanline/vignette/warmth/grain
/// layers, stamps, and Light and Contrast over the lot.
struct PhotoLookView: View {
    var image: PhotoImage
    var camera: CameraStyle
    var adjustments = PhotoAdjustments.neutral
    /// Instant photos get the white print frame when this is set.
    var framed = false
    /// Stamp text; nil draws no stamp.
    var stamp: PhotoStampText?
    /// Stamp insets as a fraction of the photo's height.
    var stampBottom: CGFloat = 0.05
    var stampTop: CGFloat = 0.05
    /// Shows the play badge and this duration.
    var videoDuration: String?
    var usesThumbnail = false
    /// Enlarges the picture inside its box, under the look: a still scene standing in for a zoomed lens.
    var magnification: CGFloat = 1

    var body: some View {
        GeometryReader { proxy in
            let model = LookRenderModel(camera: camera, adjustments: adjustments, framed: framed, stampEnabled: stamp != nil)
            let width = proxy.size.width
            let height = proxy.size.height
            if model.isFramed {
                // padding: 5.5% 5.5% 22% 5.5%, every side measured against the width.
                let side = width * InstantPrint.side
                let box = CGSize(width: width - side * 2, height: max(0, height - side - width * InstantPrint.bottom))
                ZStack(alignment: .topLeading) {
                    RSColor.printFrame
                    photo(model, size: box)
                        .offset(x: side, y: side)
                }
            } else {
                photo(model, size: CGSize(width: width, height: height))
            }
        }
    }

    private func source(_ size: CGSize) -> some View {
        PhotoPicture(image: image, usesThumbnail: usesThumbnail)
            .frame(width: size.width, height: size.height)
            .scaleEffect(magnification)
            .clipped()
    }

    private func rendered(_ model: LookRenderModel, size: CGSize) -> some View {
        ZStack {
            RSColor.photoBacking
            if model.lookOpacity < 1 {
                source(size)
            }
            if model.lookOpacity > 0 {
                developed(model, size: size)
                    .opacity(model.lookOpacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .compositingGroup()
        .colorEffect(LookShaders.overlays(model))
    }

    /// The picture as the film takes it and develops it. The glow is a second copy of the picture with
    /// only its brightest places left, blurred and screened over the first, so it is in the light the
    /// film's curve is given, as halation is. `LookRenderer` builds the same thing for files.
    private func developed(_ model: LookRenderModel, size: CGSize) -> some View {
        ZStack {
            source(size)
                .blur(radius: model.blurRadius, opaque: true)
            if model.glow.amount > 0 {
                source(size)
                    .colorEffect(LookShaders.glowSource(model))
                    .blur(radius: model.glow.radius * size.width, opaque: true)
                    .blendMode(.screen)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .compositingGroup()
        .colorEffect(LookShaders.develop(model))
    }

    private func photo(_ model: LookRenderModel, size: CGSize) -> some View {
        ZStack {
            rendered(model, size: size)
            if model.burnOpacity > 0 {
                BurnLayer(burns: model.burns, opacity: model.burnOpacity)
            }
            if let stamp {
                PhotoStampView(text: stamp, kind: model.stamp, size: size, bottomInset: stampBottom, topInset: stampTop)
            }
            if let videoDuration {
                videoBadge(model, duration: videoDuration, size: size)
            }
        }
        .frame(width: size.width, height: size.height)
        .compositingGroup()
        .colorEffect(
            LookShaders.adjust(brightness: model.brightness, contrast: model.contrast),
            isEnabled: model.needsAdjustmentPass
        )
    }

    private func videoBadge(_ model: LookRenderModel, duration: String, size: CGSize) -> some View {
        let diameter = min(72, max(28, size.width * 0.18))
        return ZStack {
            // backdrop-filter: blur(12px) — the photo again, blurred, showing only through the disc.
            rendered(model, size: size)
                .compositingGroup()
                .blur(radius: 12, opaque: true)
                .mask { Circle().frame(width: diameter, height: diameter) }
            Circle()
                .fill(RSColor.ink(0.55))
                .frame(width: diameter, height: diameter)
            RSIconView(.play, size: diameter * 0.45, filled: true)
                .foregroundStyle(RSColor.paper)
                .offset(x: diameter * 0.03)
            Text(duration)
                .font(.system(size: 11, weight: .semibold, design: .serif))
                .foregroundStyle(RSColor.paper)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(RSColor.ink(0.6), in: RoundedRectangle(cornerRadius: 9))
                .padding(.trailing, size.width * 0.05)
                .padding(.top, size.height * 0.05)
                .frame(width: size.width, height: size.height, alignment: .topTrailing)
        }
        .accessibilityHidden(true)
    }
}

/// The places rubbed darker in the tray: warm black, fading out from the middle of each.
/// `LookRenderer` draws the same gradients into the files that leave the app.
private struct BurnLayer: View {
    let burns: [Burn]
    let opacity: Double

    var body: some View {
        Canvas { context, size in
            let radius = Burn.radius * size.width
            for burn in burns where burn.amount > 0 {
                let centre = CGPoint(x: burn.x * size.width, y: burn.y * size.height)
                let dark = Color(hex: Burn.hex, opacity: burn.amount * Burn.strength * opacity)
                context.fill(
                    Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                    with: .radialGradient(
                        Gradient(colors: [dark, Color(hex: Burn.hex, opacity: 0)]),
                        center: centre, startRadius: 0, endRadius: radius
                    )
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension PhotoLookView {
    /// A library photo with its own camera, edits and clip length.
    init(photo: Photo, framed: Bool = false, stamp: PhotoStampText? = nil, usesThumbnail: Bool = false) {
        self.init(
            image: photo.image, camera: photo.camera, adjustments: photo.adjustments, framed: framed,
            stamp: stamp, videoDuration: photo.videoDurationText, usesThumbnail: usesThumbnail
        )
    }
}
