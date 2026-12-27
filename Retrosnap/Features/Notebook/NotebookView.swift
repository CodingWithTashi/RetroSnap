import SwiftUI

/// The notebook kept beside the tray: a shelf of toning baths, and a ruled page of things to find out.
struct NotebookView: View {
    @State private var viewModel: NotebookViewModel
    @Environment(\.designLayout) private var layout

    init(viewModel: NotebookViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Notebook", subtitle: viewModel.countText) {
                CircleIconButton(icon: .chevronLeft, label: "Back", action: viewModel.backTapped)
            } trailing: {
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 16)
            .padding(.top, layout.top(54))
            .padding(.bottom, 12)

            ScrollView {
                VStack(spacing: 22) {
                    shelf
                    page
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, layout.bottom(48))
            }
            .scrollIndicators(.hidden)
        }
        .background(RSColor.ink)
        .ignoresSafeArea()
        .onAppear(perform: viewModel.appeared)
    }

    // MARK: The baths

    private var shelf: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Toning baths")
                .rsText(.label)
                .foregroundStyle(RSColor.paper)
                .accessibilityAddTraits(.isHeader)
            Text(viewModel.bathText)
                .rsText(.caption)
                .foregroundStyle(RSColor.secondaryText)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(viewModel.baths) { bath in
                    VStack(spacing: 6) {
                        BathBottle(tone: bath.tone, isLocked: !bath.isOnShelf, height: 52)
                        Text(bath.tone.name)
                            .font(.system(size: 11, weight: .semibold, design: .serif))
                            .foregroundStyle(bath.isOnShelf ? RSColor.paper : RSColor.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(bath.caption)
                            .font(.system(size: 10))
                            .foregroundStyle(RSColor.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement()
                    .accessibilityLabel(viewModel.accessibilityLabel(for: bath))
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 12)
            .overlay(alignment: .bottom) {
                // The shelf the bottles stand on.
                Capsule().fill(RSColor.raised).frame(height: 4).offset(y: -44)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RSColor.surface, in: RoundedRectangle(cornerRadius: RSRadius.group))
    }

    // MARK: The page

    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("FOUND OUT AT THE TRAY")
                .font(RSFont.engraved(11))
                .kerning(2)
                .foregroundStyle(RSColor.onPaper.opacity(0.55))
                .padding(.leading, 58)
                .frame(height: 44)
                .accessibilityHidden(true)
            ForEach(viewModel.entries) { entry in
                rule
                row(entry)
            }
            rule
            Color.clear.frame(height: 26)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            Color(hex: 0xEFE6D0)
            // The margin every notebook has.
            Color(hex: 0xD9584A, opacity: 0.45)
                .frame(width: 1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 46)
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .shadow(color: .black.opacity(0.45), radius: 14, y: 10)
    }

    private var rule: some View {
        Color(hex: 0x6F8FB0, opacity: 0.32).frame(height: 1)
    }

    private func row(_ entry: NotebookEntry) -> some View {
        HStack(alignment: .center, spacing: 22) {
            mark(isFound: entry.isFound)
                .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.discovery.title)
                    .rsText(.labelSmall)
                    .foregroundStyle(RSColor.onPaper.opacity(entry.isFound ? 1 : 0.5))
                Text(entry.discovery.text)
                    .rsText(.caption)
                    .foregroundStyle(RSColor.onPaper.opacity(entry.isFound ? 0.7 : 0.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 10)
        .padding(.trailing, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 62)
        .accessibilityElement()
        .accessibilityLabel(viewModel.accessibilityLabel(for: entry))
    }

    /// A red stamp beside what has been found, an empty ring beside what has not.
    @ViewBuilder
    private func mark(isFound: Bool) -> some View {
        if isFound {
            Circle()
                .fill(RSColor.safelight.opacity(0.9))
                .overlay {
                    RSIconView(.check, size: 15, lineWidth: 2.6)
                        .foregroundStyle(Color(hex: 0xEFE6D0))
                }
                .rotationEffect(.degrees(-8))
        } else {
            Circle()
                .strokeBorder(RSColor.onPaper.opacity(0.3), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
        }
    }
}
