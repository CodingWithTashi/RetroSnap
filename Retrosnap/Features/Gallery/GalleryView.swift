import SwiftUI

struct GalleryView: View {
    @State private var viewModel: GalleryViewModel
    @Environment(\.designLayout) private var layout

    init(viewModel: GalleryViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    private let margin = 16.0
    private let gap = 12.0
    /// The white edge of the paper around a picture.
    private let border = 5.0

    var body: some View {
        ZStack {
            RSColor.ink
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if let waiting = viewModel.waitingText {
                        waitingRow(waiting)
                    }
                    ForEach(viewModel.sections) { section in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(section.title)
                                .rsText(.label)
                                .foregroundStyle(RSColor.paper)
                            Text(section.countText)
                                .rsText(.caption)
                                .foregroundStyle(RSColor.secondaryText)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        .padding(.bottom, 4)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)

                        ForEach(section.lines) { line in
                            dryingLine(line)
                        }
                    }
                    if viewModel.isEmpty {
                        emptyState
                    }
                }
                .padding(.top, layout.top(104))
                .padding(.bottom, layout.bottom(130))
            }
            .scrollIndicators(.hidden)

            topBar
                .frame(maxHeight: .infinity, alignment: .top)

            cameraButton
                .padding(.bottom, layout.bottom(40))
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .ignoresSafeArea()
    }

    /// Three prints pegged to a string, each hanging a little off straight.
    private func dryingLine(_ line: DryingLine) -> some View {
        let count = Double(DryingLine.length)
        let width = (Double(layout.size.width) - margin * 2 - gap * (count - 1)) / count
        return HStack(alignment: .top, spacing: gap) {
            ForEach(line.photos) { photo in
                hangingPrint(photo, width: width)
            }
        }
        .padding(.horizontal, margin)
        .padding(.top, 18)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .top) {
            DryingString()
                .stroke(Color(hex: 0xCDBF9F, opacity: 0.55), lineWidth: 1.2)
                .frame(height: 8)
                .padding(.top, 9)
                .accessibilityHidden(true)
        }
    }

    private func hangingPrint(_ photo: Photo, width: Double) -> some View {
        let picture = width - border * 2
        return Button {
            viewModel.open(photo)
        } label: {
            RSColor.surface
                .frame(width: picture, height: picture * 4 / 3)
                .overlay { PhotoLookView(photo: photo, usesThumbnail: true) }
                .clipped()
                .padding(border)
                .background(RSColor.printPaper.shadow(.drop(color: .black.opacity(0.5), radius: 7, y: 6)))
                .overlay(alignment: .top) {
                    Peg().offset(y: -11)
                }
                .rotationEffect(.degrees(DryingLine.tilt(for: photo.id)), anchor: .top)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(viewModel.accessibilityLabel(for: photo))
    }

    private func waitingRow(_ text: String) -> some View {
        Button(action: viewModel.darkroomTapped) {
            HStack(spacing: 10) {
                Circle()
                    .fill(RSColor.safelight)
                    .frame(width: 8, height: 8)
                Text(text)
                    .rsText(.bodySmall)
                    .foregroundStyle(RSColor.paper)
                Spacer(minLength: 0)
                Text("Develop")
                    .rsText(.labelSmall)
                    .foregroundStyle(RSColor.butter)
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(RSColor.surface, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
        .padding(.horizontal, margin)
        .padding(.top, 14)
        .accessibilityLabel("\(text). Develop")
    }

    private var topBar: some View {
        HStack {
            CircleIconButton(icon: .chevronDown, label: "Close photos", action: viewModel.closeTapped)
            Spacer(minLength: 0)
            Text("Photos")
                .rsText(.label)
                .foregroundStyle(RSColor.paper)
                .frame(height: 44)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            CircleIconButton(icon: .gear, label: "Settings", iconSize: 20, lineWidth: 1.8, action: viewModel.settingsTapped)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .frame(height: layout.top(100), alignment: .bottom)
        .background {
            Rectangle().fill(.ultraThinMaterial)
            RSColor.ink(0.86)
        }
    }

    private var cameraButton: some View {
        let primary = viewModel.isActionPrimary
        return Button(action: viewModel.cameraTapped) {
            HStack(spacing: 10) {
                RSIconView(.camera, size: 20, lineWidth: 2)
                Text(viewModel.actionTitle).rsText(.labelSmall)
            }
            .foregroundStyle(primary ? RSColor.onButter : RSColor.paper)
            .padding(.leading, 18)
            .padding(.trailing, 22)
            .frame(height: 52)
            .background(primary ? RSColor.butter : Color(hex: 0x223029, opacity: 0.92), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .compositingGroup()
        .shadow(color: .black.opacity(0.4), radius: 15, y: 10)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            CSSLinearGradient(degrees: 160, colors: [Color(hex: 0x33443B), Color(hex: 0x18231E)])
                .padding(EdgeInsets(top: 9, leading: 9, bottom: 32, trailing: 9))
                .frame(width: 120, height: 146)
                .background(RSColor.printFrame, in: RoundedRectangle(cornerRadius: 8))
                .compositingGroup()
                .rotationEffect(.degrees(-4))
                .shadow(color: .black.opacity(0.4), radius: 20, y: 20)
                .accessibilityHidden(true)
            Text("No photos yet")
                .rsText(.heading)
                .foregroundStyle(RSColor.paper)
                .padding(.top, 14)
            Text("Your prints hang here once you have\ndeveloped them.")
                .rsText(.bodySmall.lineHeight(1.4).multiline())
                .foregroundStyle(RSColor.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 48)
        .frame(maxWidth: .infinity)
        .frame(height: 560)
        .accessibilityElement(children: .combine)
    }
}

/// The string the prints hang from. It sags a little between the edges of the screen.
private struct DryingString: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

/// A wooden clothes peg, seen from the front.
private struct Peg: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 2)
                .fill(LinearGradient(
                    colors: [Color(hex: 0xE3C590), Color(hex: 0xB48C52)], startPoint: .leading, endPoint: .trailing
                ))
            Rectangle()
                .fill(Color(hex: 0x6B4E2A, opacity: 0.7))
                .frame(width: 1)
            Capsule()
                .fill(Color(hex: 0x9A9A92))
                .frame(width: 10, height: 2.5)
                .offset(y: -3)
        }
        .frame(width: 8, height: 22)
        .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
        .accessibilityHidden(true)
    }
}
