import SwiftUI

/// The hero: an 84pt green ring around a butter-yellow button that becomes record, then stop.
struct ShutterButton: View {
    let appearance: ShutterAppearance
    /// Held slightly pressed, as on the capture board.
    var isPosed = false
    var isDimmed = false
    let label: String
    /// Called as a finger comes down on the button.
    var onPress: () -> Void = {}
    let action: () -> Void

    private var innerSize: CGFloat {
        switch appearance {
        case .photo: 66
        case .video: 62
        case .recording: 30
        }
    }

    private var innerRadius: CGFloat {
        appearance == .recording ? 8 : innerSize / 2
    }

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: innerRadius, style: .circular)
                .fill(innerFill)
                .frame(width: innerSize, height: innerSize)
                .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                .scaleEffect(isPosed ? 0.9 : 1)
                .animation(RSMotion.shutterMorph, value: appearance)
                .frame(width: 84, height: 84)
                .background(.black.opacity(0.12), in: Circle())
                .overlay { Circle().strokeBorder(RSColor.leather, lineWidth: 5) }
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.92, onPress: onPress))
        .opacity(isDimmed ? 0.35 : 1)
        .accessibilityLabel(label)
    }

    private var innerFill: AnyShapeStyle {
        if appearance == .photo {
            // radial-gradient(circle at 38% 30%, #FFF3C9, #F1D48A 55%, #B9934A), sized to the farthest corner,
            // with the top light and pressed-in bottom shadow from the design.
            AnyShapeStyle(
                RadialGradient(
                    stops: [
                        .init(color: Color(hex: 0xFFF3C9), location: 0),
                        .init(color: Color(hex: 0xF1D48A), location: 0.55),
                        .init(color: Color(hex: 0xB9934A), location: 1),
                    ],
                    center: UnitPoint(x: 0.38, y: 0.30),
                    startRadius: 0,
                    endRadius: 61.7
                )
                .shadow(.inner(color: .black.opacity(0.18), radius: 3, y: -3))
                .shadow(.inner(color: .white.opacity(0.5), radius: 1, y: 2))
            )
        } else {
            AnyShapeStyle(
                RSColor.record
                    .shadow(.inner(color: .black.opacity(0.18), radius: 3, y: -3))
                    .shadow(.inner(color: .white.opacity(0.5), radius: 1, y: 2))
            )
        }
    }
}
