import Foundation
import Observation

nonisolated struct GallerySection: Identifiable, Hashable, Sendable {
    /// Start of the day the photos were taken.
    let id: Date
    let title: String
    let countText: String
    let photos: [Photo]

    /// The day's prints as they hang: three to a line.
    var lines: [DryingLine] {
        stride(from: 0, to: photos.count, by: DryingLine.length).map { start in
            DryingLine(photos: Array(photos[start..<min(start + DryingLine.length, photos.count)]))
        }
    }
}

/// One line of prints hung up to dry.
nonisolated struct DryingLine: Identifiable, Hashable, Sendable {
    static let length = 3
    /// The furthest a print hangs off straight, in degrees.
    static let sway = 2.4

    let photos: [Photo]

    var id: Photo.ID {
        photos.first?.id ?? ""
    }

    /// How a print hangs from its peg. It comes from the photo's id, so a print hangs the same way every
    /// time it is seen.
    static func tilt(for id: Photo.ID) -> Double {
        // FNV-1a, so that ids one character apart hang quite differently.
        var hash: UInt32 = 2_166_136_261
        for byte in id.utf8 {
            hash = (hash ^ UInt32(byte)) &* 16_777_619
        }
        let mixed = (hash ^ (hash >> 15)) % 1000
        return (Double(mixed) / 999 * 2 - 1) * sway
    }
}

@Observable
final class GalleryViewModel {
    @ObservationIgnored private let photos: any PhotoStoring
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let dayLabeler: DayLabeler

    init(photos: any PhotoStoring, router: AppRouter, dayLabeler: DayLabeler) {
        self.photos = photos
        self.router = router
        self.dayLabeler = dayLabeler
    }

    /// Photos grouped by day, newest day first; inside a day they keep library order.
    var sections: [GallerySection] {
        let grouped = Dictionary(grouping: photos.prints) { dayLabeler.startOfDay($0.capturedAt) }
        return grouped.keys.sorted(by: >).map { day in
            let items = grouped[day] ?? []
            return GallerySection(id: day, title: dayLabeler.label(for: day), countText: "\(items.count)", photos: items)
        }
    }

    var isEmpty: Bool {
        photos.prints.isEmpty
    }

    /// The floating button: a quiet way back to the camera, or the one primary action when there is nothing here.
    var actionTitle: String {
        isEmpty ? "Take a photo" : "Camera"
    }

    var isActionPrimary: Bool {
        isEmpty
    }

    /// The sheets still to be developed, said on the way in to the darkroom. Nil when there are none.
    var waitingText: String? {
        let count = photos.waitingSheets.count
        guard count > 0 else { return nil }
        return count == 1 ? "1 sheet is waiting in the darkroom" : "\(count) sheets are waiting in the darkroom"
    }

    func darkroomTapped() {
        router.push(.darkroom(nil))
    }

    func accessibilityLabel(for photo: Photo) -> String {
        let name = photo.isCollage ? "Collage" : "\(photo.camera.name) \(photo.isVideo ? "video" : "photo")"
        return "\(name), \(dayLabeler.label(for: photo.capturedAt))"
    }

    func open(_ photo: Photo) {
        router.push(.viewer(photo.id))
    }

    func closeTapped() {
        router.returnToCamera()
    }

    func cameraTapped() {
        router.returnToCamera()
    }

    func settingsTapped() {
        router.push(.settings)
    }
}
