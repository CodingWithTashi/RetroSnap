import SwiftUI

/// A tray under a red light. The sheet in it is held down with a finger until the picture has come up.
struct DarkroomView: View {
    @State private var viewModel: DarkroomViewModel
    @Environment(\.designLayout) private var layout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isHolding = false

    init(viewModel: DarkroomViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    /// The white light comes on when a print is lifted.
    private var isLit: Bool {
        viewModel.phase == .lifted
    }

    var body: some View {
        ZStack {
            Color(hex: 0x120403)
            RSColor.ink.opacity(isLit || viewModel.phase == .done ? 1 : 0)
            RadialGradient(
                colors: [RSColor.safelight.opacity(0.5), RSColor.safelight.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.02), startRadius: 0, endRadius: layout.size.height * 0.62
            )
            .opacity(isLit || viewModel.phase == .done ? 0.12 : 1)

            VStack(spacing: 0) {
                header
                if viewModel.phase == .done {
                    done
                } else {
                    bench
                }
            }
            .padding(.top, layout.top(54))
            .padding(.bottom, layout.bottom(40))
        }
        .ignoresSafeArea()
        .animation(reduceMotion ? nil : .easeOut(duration: 0.7), value: isLit)
        .onChange(of: isHolding) { _, isHolding in
            viewModel.holding(isHolding)
        }
        .onDisappear(perform: viewModel.disappeared)
    }

    private var header: some View {
        ScreenHeader(title: "Darkroom", subtitle: viewModel.phase == .done ? nil : viewModel.countText) {
            CircleIconButton(icon: .close, label: "Back to camera", fill: .black.opacity(0.35), action: viewModel.closeTapped)
        } trailing: {
            if viewModel.phase == .done {
                Color.clear.frame(width: 44, height: 44)
            } else {
                CircleIconButton(
                    icon: .trash, label: "Throw this sheet away", fill: .black.opacity(0.35), action: viewModel.discardTapped
                )
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: Developing

    private var bench: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                // The sheet keeps its 3:4 shape inside the tray's rim, whatever room there is.
                let height = min(proxy.size.height - 56, (proxy.size.width - 96) * 4 / 3)
                tray(sheet: CGSize(width: height * 3 / 4, height: height))
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }

            VStack(spacing: 6) {
                Text(viewModel.title)
                    .rsText(.heading)
                    .foregroundStyle(RSColor.paper)
                    .multilineTextAlignment(.center)
                Text(viewModel.message)
                    .rsText(.bodySmall)
                    .foregroundStyle(RSColor.tertiaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 18)
            .accessibilityElement(children: .combine)

            Group {
                if isLit {
                    liftedActions
                } else {
                    waitingActions
                }
            }
            .frame(height: 124, alignment: .bottom)
        }
    }

    private func tray(sheet: CGSize) -> some View {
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
            paper(sheet)
                .scaleEffect(isLit && !reduceMotion ? 1.03 : 1)
                .rotationEffect(.degrees(isLit && !reduceMotion ? -1.2 : 0))
        }
    }

    private func paper(_ size: CGSize) -> some View {
        ZStack {
            RSColor.printPaper
            if let photo = viewModel.photo {
                PhotoLookView(
                    image: photo.image, camera: photo.camera, adjustments: viewModel.adjustments,
                    framed: true, stamp: viewModel.stamp
                )
                .opacity(viewModel.emergence)
                .padding(photo.camera == .instant ? 0 : 10)
            }
        }
        .frame(width: size.width, height: size.height)
        .compositingGroup()
        // Under the safelight everything is red; the true colours are only seen when it is lifted out.
        .grayscale(isLit ? 0 : 1)
        .colorMultiply(isLit ? .white : RSColor.safelitPaper)
        .overlay { Ripples(isMoving: viewModel.phase == .developing && !reduceMotion).clipped() }
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .shadow(color: .black.opacity(0.5), radius: isLit ? 22 : 4, y: isLit ? 16 : 2)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($isHolding) { _, isHolding, _ in
                    isHolding = true
                }
        )
        .accessibilityElement()
        .accessibilityLabel(viewModel.title)
        .accessibilityHint(viewModel.phase == .blank ? "Double tap to develop this photo" : "")
        .accessibilityAddTraits(viewModel.phase == .blank ? .isButton : .isImage)
        .accessibilityAction(.default, viewModel.developWithoutHolding)
    }

    private var waitingActions: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Array(viewModel.sheets.enumerated()), id: \.element.id) { index, sheet in
                        Button {
                            viewModel.pick(sheet.id)
                        } label: {
                            SheetTab(number: index + 1, camera: sheet.camera, isSelected: sheet.id == viewModel.currentID)
                        }
                        .buttonStyle(PressScaleStyle(scale: 0.95))
                        .accessibilityLabel("Sheet \(index + 1), \(sheet.camera.name)")
                        .accessibilityAddTraits(sheet.id == viewModel.currentID ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 3)
            }
            .scrollIndicators(.hidden)
            .frame(height: 62)
            QuietButton(title: "Develop all for me", fillsWidth: true, action: viewModel.developAllTapped)
        }
        .opacity(viewModel.phase == .developing ? 0.25 : 1)
        .allowsHitTesting(viewModel.phase != .developing)
    }

    private var liftedActions: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                QuietButton(title: "Start over", fillsWidth: true, action: viewModel.startOverTapped)
                if viewModel.hasLeak {
                    QuietButton(title: viewModel.leakTitle, fillsWidth: true, action: viewModel.leakTapped)
                }
            }
            PrimaryButton(title: "Keep this print", action: viewModel.keepTapped)
        }
        .padding(.horizontal, 24)
    }

    // MARK: Nothing left

    private var done: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            if let film = viewModel.nextFilm {
                FilmBox(camera: film)
                    .frame(width: 128, height: 160)
                    .rotationEffect(.degrees(-4))
                    .shadow(color: .black.opacity(0.4), radius: 20, y: 16)
                    .padding(.bottom, 16)
            }
            Text(viewModel.title)
                .rsText(.heading)
                .foregroundStyle(RSColor.paper)
                .accessibilityAddTraits(.isHeader)
            Text(viewModel.message)
                .rsText(.bodySmall)
                .foregroundStyle(RSColor.secondaryText)
                .multilineTextAlignment(.center)
            Capsule()
                .fill(RSColor.raised)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(RSColor.butter).frame(width: proxy.size.width * viewModel.filmProgress)
                    }
                }
                .frame(width: 200, height: 6)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            PrimaryButton(title: "Take another", icon: .camera, action: viewModel.closeTapped)
            QuietButton(title: "See your prints", fillsWidth: true, action: viewModel.printsTapped)
        }
        .padding(.horizontal, 24)
    }
}

/// A blank sheet in the row of those waiting: its number, and its film's colour along the edge.
private struct SheetTab: View {
    let number: Int
    let camera: CameraStyle
    let isSelected: Bool

    var body: some View {
        Text("\(number)")
            .font(RSFont.engraved(15))
            .foregroundStyle(Color(hex: 0x3A0C05))
            .frame(width: 42, height: 56)
            .background(Color(hex: isSelected ? 0xFF8F78 : 0xB8412C))
            .overlay(alignment: .bottom) { Color(hex: camera.accentHex).frame(height: 5) }
            .clipShape(RoundedRectangle(cornerRadius: 3))
    }
}

/// Light moving over the developer while a sheet is rocked in it.
private struct Ripples: View {
    let isMoving: Bool

    var body: some View {
        TimelineView(.animation(paused: !isMoving)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                for band in 0..<5 {
                    var path = Path()
                    let base = size.height * (Double(band) + 0.5) / 5
                    for x in stride(from: 0.0, through: size.width, by: 8) {
                        let y = base + 14 * sin(x / 46 + time * 1.7 + Double(band) * 1.9) + 9 * sin(time * 0.9 + Double(band))
                        x == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
                    }
                    context.stroke(path, with: .color(.white.opacity(0.10)), lineWidth: 10)
                }
            }
        }
        .blur(radius: 5)
        .opacity(isMoving ? 1 : 0)
        .animation(.easeInOut(duration: 0.4), value: isMoving)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
