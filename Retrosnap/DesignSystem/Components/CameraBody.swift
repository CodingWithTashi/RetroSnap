import SwiftUI

/// Where the parts of the camera sit on the screen. The viewfinder is a 3:4 window, the shape of the photo itself.
nonisolated struct CameraBodyLayout: Equatable, Sendable {
    let window: CGRect
    /// The top of the ivory base that carries the shutter.
    let baseTop: CGFloat

    init(_ layout: DesignLayout) {
        baseTop = layout.size.height - layout.bottom(206)
        let top = layout.top(112)
        // The nameplate goes between the window and the base.
        let height = max(0, min((layout.size.width - 32) * 4 / 3, baseTop - 44 - top))
        let width = height * 3 / 4
        window = CGRect(x: (layout.size.width - width) / 2, y: top, width: width, height: height)
    }
}

/// The camera itself: green leatherette over an ivory enamel base, with the window's metal rim.
struct CameraBody: View {
    let layout: CameraBodyLayout
    let nameplate: String
    let counter: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            Leatherette()
            LinearGradient(colors: [.black.opacity(0.5), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: layout.window.minY)

            VStack(spacing: 0) {
                RSColor.enamelShade.frame(height: 2)
                LinearGradient(colors: [RSColor.enamel, RSColor.enamelShade], startPoint: .top, endPoint: .bottom)
            }
            .shadow(color: .black.opacity(0.5), radius: 6, y: -2)
            .padding(.top, layout.baseTop)

            RoundedRectangle(cornerRadius: 16)
                .fill(.black)
                .strokeBorder(
                    LinearGradient(colors: [RSColor.enamelShade, Color(hex: 0x6E664F)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 2
                )
                .frame(width: layout.window.width + 14, height: layout.window.height + 14)
                .offset(x: layout.window.minX - 7, y: layout.window.minY - 7)

            HStack {
                Text(nameplate).kerning(3)
                Spacer(minLength: 0)
                Text(counter).kerning(1)
            }
            .font(RSFont.engraved(11))
            .foregroundStyle(RSColor.enamel.opacity(0.85))
            .frame(width: layout.window.width, height: layout.baseTop - layout.window.maxY - 7)
            .offset(x: layout.window.minX, y: layout.window.maxY + 7)
        }
        .accessibilityHidden(true)
    }
}

/// Pebbled leather, drawn once as a small tile and repeated.
struct Leatherette: View {
    private static let tile: UIImage = {
        let side = 96.0
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            UIColor(RSColor.leather).setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            var seed: UInt32 = 7
            func random() -> Double {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                return Double(seed >> 8) / Double(1 << 24)
            }
            for row in 0..<16 {
                for column in 0..<16 {
                    let x = Double(column) * 6 + random() * 4
                    let y = Double(row) * 6 + random() * 4
                    let size = 3.5 + random() * 2.5
                    // Drawn again across the edges, so that the tiles meet without a seam.
                    for dx in [0, -side] {
                        for dy in [0, -side] {
                            UIColor.black.withAlphaComponent(0.28).setFill()
                            context.cgContext.fillEllipse(in: CGRect(x: x + dx + 0.6, y: y + dy + 0.9, width: size, height: size))
                            UIColor.white.withAlphaComponent(0.055).setFill()
                            context.cgContext.fillEllipse(in: CGRect(x: x + dx, y: y + dy, width: size * 0.8, height: size * 0.8))
                        }
                    }
                }
            }
        }
    }()

    var body: some View {
        Image(uiImage: Self.tile)
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }
}

/// A film in its box: a printed band in the film's colour over a picture taken with it.
struct FilmBox: View {
    let camera: CameraStyle
    /// Shown across a box that has not been earned yet.
    var lockedText: String?

    var body: some View {
        VStack(spacing: 0) {
            Text(camera.badge.uppercased())
                .font(RSFont.engraved(9))
                .kerning(0.4)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(RSColor.onAccent)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .background(Color(hex: camera.accentHex))
            PhotoLookView(image: .sample(camera.sample), camera: camera, usesThumbnail: true)
                .overlay {
                    if let lockedText {
                        RSColor.ink(0.62)
                        Text(lockedText)
                            .rsText(.chip)
                            .foregroundStyle(RSColor.paper)
                            .multilineTextAlignment(.center)
                    }
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
