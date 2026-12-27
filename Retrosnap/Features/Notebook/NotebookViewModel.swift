import Foundation
import Observation

/// One line of the notebook: something to find out at the tray, found or not.
nonisolated struct NotebookEntry: Identifiable, Hashable, Sendable {
    let discovery: Discovery
    let isFound: Bool

    var id: Discovery { discovery }
}

/// A toning bath on the shelf, or the place where it will stand.
nonisolated struct NotebookBath: Identifiable, Hashable, Sendable {
    let tone: PrintTone
    let isOnShelf: Bool
    /// Under a bath still to be earned: how many notes it takes.
    let caption: String

    var id: PrintTone { tone }
}

/// The darkroom notebook: what has been found out so far, what is still to find, and the baths it has earned.
@Observable
final class NotebookViewModel {
    @ObservationIgnored private let settings: any SettingsStoring
    @ObservationIgnored private let router: AppRouter

    init(settings: any SettingsStoring, router: AppRouter) {
        self.settings = settings
        self.router = router
    }

    private var found: Int {
        settings.discoveries.count
    }

    var entries: [NotebookEntry] {
        Discovery.allCases.map { NotebookEntry(discovery: $0, isFound: settings.discoveries.contains($0)) }
    }

    var countText: String {
        "\(found) of \(Discovery.allCases.count) found"
    }

    var baths: [NotebookBath] {
        PrintTone.baths.map { tone in
            let isOnShelf = tone.notesNeeded <= found
            return NotebookBath(tone: tone, isOnShelf: isOnShelf, caption: isOnShelf ? "On the shelf" : "\(tone.notesNeeded) notes")
        }
    }

    var bathText: String {
        guard let next = PrintTone.next(afterNotes: found) else { return "Every bath is on your shelf." }
        let left = next.notesNeeded - found
        return "\(left == 1 ? "1 more note" : "\(left) more notes") for the \(next.name.lowercased()) bath."
    }

    func accessibilityLabel(for entry: NotebookEntry) -> String {
        "\(entry.discovery.title). \(entry.isFound ? "Found" : "Not found yet"). \(entry.discovery.text)"
    }

    func accessibilityLabel(for bath: NotebookBath) -> String {
        "\(bath.tone.name) bath, \(bath.isOnShelf ? "on the shelf" : "at \(bath.caption)")"
    }

    /// Everything written so far has now been read.
    func appeared() {
        settings.notesSeen = found
    }

    func backTapped() {
        router.back()
    }
}
