import SwiftUI

/// A toning bath in its bottle: brown glass with the bath's colour on the label.
struct BathBottle: View {
    let tone: PrintTone
    /// A bath still to be earned is an empty outline.
    var isLocked = false
    var height: CGFloat = 40

    var body: some View {
        let width = height * 0.6
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(Color(hex: 0x15100C))
                .frame(width: width * 0.46, height: height * 0.12)
            Rectangle()
                .fill(glass)
                .frame(width: width * 0.34, height: height * 0.12)
            UnevenRoundedRectangle(
                topLeadingRadius: width * 0.3, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: width * 0.3
            )
            .fill(glass)
            .overlay {
                if !isLocked {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color(hex: tone.bottleHex))
                        .padding(.horizontal, width * 0.14)
                        .padding(.top, height * 0.26)
                        .padding(.bottom, height * 0.12)
                }
            }
            .overlay {
                if isLocked {
                    UnevenRoundedRectangle(
                        topLeadingRadius: width * 0.3, bottomLeadingRadius: 3, bottomTrailingRadius: 3,
                        topTrailingRadius: width * 0.3
                    )
                    .strokeBorder(RSColor.secondaryText.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .frame(width: width)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    private var glass: Color {
        isLocked ? .clear : Color(hex: 0x4A3323)
    }
}
