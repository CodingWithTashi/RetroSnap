import SwiftUI

/// The developer tray on the bench, with a sheet of paper lying in it. Under the red light the tray is red
/// too; when the white light comes on the sheet is lifted a little out of it.
struct DeveloperTray<Sheet: View>: View {
    /// The size of the sheet the tray is made to hold.
    let sheet: CGSize
    let isLit: Bool
    @ViewBuilder var content: Sheet
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(
                    colors: [Color(hex: 0xD9CDB2), Color(hex: 0xA99B7E)], startPoint: .top, endPoint: .bottom
                ))
                .frame(width: sheet.width + 48, height: sheet.height + 40)
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: 0x3B2F25).shadow(.inner(color: .black.opacity(0.7), radius: 10, y: 5)))
                .frame(width: sheet.width + 26, height: sheet.height + 18)
        }
        .colorMultiply(isLit ? .white : Color(hex: 0xC9361F))
        .overlay {
            content
                .scaleEffect(isLit && !reduceMotion ? 1.03 : 1)
                .rotationEffect(.degrees(isLit && !reduceMotion ? -1.2 : 0))
        }
    }
}

extension View {
    /// How paper looks in the darkroom: under the red light it has no colour of its own, only the lamp's.
    func safelit(_ isSafelit: Bool) -> some View {
        grayscale(isSafelit ? 1 : 0)
            .colorMultiply(isSafelit ? RSColor.safelitPaper : .white)
    }
}
