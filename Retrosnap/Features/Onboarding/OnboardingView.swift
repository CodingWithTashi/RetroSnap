import SwiftUI

/// Shows the current onboarding step. Steps slide like a push but there is no way back, as in the design.
struct OnboardingView: View {
    let step: OnboardingStep
    let viewModel: OnboardingViewModel

    var body: some View {
        ZStack {
            switch step {
            case .welcome:
                WelcomeView(onContinue: viewModel.continueTapped)
            case .howItWorks:
                HowItWorksView(onContinue: viewModel.continueTapped)
            case .cameraPermission, .photosPermission:
                PermissionView(
                    content: viewModel.permission(for: step),
                    onAllow: viewModel.allowTapped,
                    onNotNow: viewModel.notNowTapped
                )
            }
        }
        .id(step)
        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
    }
}

struct WelcomeView: View {
    let onContinue: () -> Void
    @State private var isDeveloped = false
    @Environment(\.designLayout) private var layout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            RSColor.ink
            // The picture arrives as it does in the darkroom: red first, then its own colours.
            PhotoLookView(image: .sample(.welcomeHero), camera: .film)
                .frame(height: 560)
                .grayscale(isDeveloped ? 0 : 1)
                .colorMultiply(isDeveloped ? .white : RSColor.safelitPaper)
                .onAppear {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.8).delay(0.7)) {
                        isDeveloped = true
                    }
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [RSColor.ink(0), RSColor.ink], startPoint: .top, endPoint: .bottom)
                        .frame(height: 220)
                }
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    LogoMark()
                    Text("RetroSnap")
                        .rsText(.wordmark)
                        .foregroundStyle(RSColor.paper)
                }
                .frame(height: 34)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Text("Take the photo. Then develop it\nyourself, under the red light.")
                    .rsText(.body.lineHeight(1.4).multiline())
                    .foregroundStyle(RSColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)
                Spacer(minLength: 0)
                PrimaryButton(title: "Continue", action: onContinue)
            }
            .padding(.horizontal, 32)
            .padding(.top, 520)
            .padding(.bottom, layout.bottom(44))
        }
        .ignoresSafeArea()
    }
}

/// The red-lamp mark beside the wordmark.
struct LogoMark: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(RSColor.printPaper)
            .frame(width: 25, height: 31)
            .overlay {
                Circle().fill(RSColor.safelight).frame(width: 15, height: 15).offset(y: -3)
            }
            .rotationEffect(.degrees(-7))
            .accessibilityHidden(true)
    }
}

struct HowItWorksView: View {
    let onContinue: () -> Void
    @Environment(\.designLayout) private var layout

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Every print is").rsText(.title.lineHeight(1.15).tracking(-0.01))
                Text("made by hand").rsText(.title.lineHeight(1.15).tracking(-0.01))
            }
            .foregroundStyle(RSColor.paper)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            VStack(spacing: 14) {
                StepCard(number: 1, title: "Choose a camera", detail: "Six to start with, five more to earn.") {
                    cameraGrid
                }
                StepCard(number: 2, title: "Take a photo", detail: "It waits in your darkroom as a blank sheet.") {
                    Image(SampleImage.tile(1016).full)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 104, height: 104)
                        .overlay(alignment: .bottom) {
                            Circle()
                                .fill(RSColor.paper)
                                .frame(width: 22, height: 22)
                                .frame(width: 34, height: 34)
                                .overlay { Circle().strokeBorder(RSColor.butter, lineWidth: 3) }
                                .padding(.bottom, 10)
                        }
                }
                StepCard(number: 3, title: "Develop it", detail: "Hold it in the tray. Lift it when you like it.") {
                    PhotoLookView(image: .sample(.tile(1016)), camera: .nocturne)
                        .colorMultiply(RSColor.safelitPaper)
                }
            }
            .padding(.top, 28)

            Spacer(minLength: 0)
            PrimaryButton(title: "Continue", action: onContinue)
        }
        .padding(.horizontal, 24)
        .padding(.top, layout.top(96))
        .padding(.bottom, layout.bottom(44))
        .background(RSColor.ink)
        .ignoresSafeArea()
    }

    /// Four looks in a 2x2 grid; the outer corners follow the tile's 16pt radius.
    private var cameraGrid: some View {
        let cells: [(Int, CameraStyle, UnevenRoundedRectangle)] = [
            (1015, .film, .init(topLeadingRadius: 12, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 4)),
            (237, .disposable, .init(topLeadingRadius: 4, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 12)),
            (1027, .instant, .init(topLeadingRadius: 4, bottomLeadingRadius: 12, bottomTrailingRadius: 4, topTrailingRadius: 4)),
            (1039, .camcorder, .init(topLeadingRadius: 4, bottomLeadingRadius: 4, bottomTrailingRadius: 12, topTrailingRadius: 4)),
        ]
        return LazyVGrid(columns: [GridItem(.fixed(47.5), spacing: 3), GridItem(.fixed(47.5))], spacing: 3) {
            ForEach(cells, id: \.0) { cell in
                PhotoLookView(image: .sample(.tile(cell.0)), camera: cell.1)
                    .frame(width: 47.5, height: 47.5)
                    .clipShape(cell.2)
            }
        }
        .frame(width: 104, height: 104)
        .background(RSColor.raised)
    }
}

private struct StepCard<Thumbnail: View>: View {
    let number: Int
    let title: String
    let detail: String
    @ViewBuilder var thumbnail: Thumbnail

    var body: some View {
        HStack(spacing: 16) {
            thumbnail
                .frame(width: 104, height: 104)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Step \(number)")
                    .rsText(.text(13, .semibold))
                    .foregroundStyle(RSColor.butter)
                Text(title)
                    .rsText(.label)
                    .foregroundStyle(RSColor.paper)
                Text(detail)
                    .rsText(.caption.lineHeight(1.35).multiline())
                    .foregroundStyle(RSColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(RSColor.surface, in: RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

struct PermissionView: View {
    let content: PermissionContent
    let onAllow: () -> Void
    let onNotNow: () -> Void
    @Environment(\.designLayout) private var layout

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 20) {
                iconDisc
                Text(content.title)
                    .rsText(.title.lineHeight(1.15).tracking(-0.01))
                    .foregroundStyle(RSColor.paper)
                    .accessibilityAddTraits(.isHeader)
                Text(content.message)
                    .rsText(.body.lineHeight(1.4).multiline())
                    .foregroundStyle(RSColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 300)
            }
            .frame(maxHeight: .infinity)

            VStack(spacing: 8) {
                PrimaryButton(title: content.actionTitle, action: onAllow)
                QuietButton(title: "Not now", fillsWidth: true, action: onNotNow)
                    .opacity(content.offersNotNow ? 1 : 0)
                    .disabled(!content.offersNotNow)
                    .accessibilityHidden(!content.offersNotNow)
            }
        }
        .padding(.horizontal, 32)
        .padding(.bottom, layout.bottom(44))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RSColor.ink)
        .ignoresSafeArea()
    }

    private var iconDisc: some View {
        Circle()
            .fill(RadialGradient(
                colors: [Color(hex: 0x2A3A32), RSColor.surface],
                center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 103.1
            ))
            .frame(width: 132, height: 132)
            .background {
                // box-shadow: 0 0 0 10px butter 8%, 0 0 0 22px butter 4%
                Circle().fill(RSColor.butter.opacity(0.04)).padding(-22)
                Circle().fill(RSColor.butter.opacity(0.08)).padding(-10)
            }
            .overlay {
                RSIconView(content.icon, size: 56, lineWidth: 1.6)
                    .foregroundStyle(RSColor.butter)
            }
            .accessibilityHidden(true)
    }
}
