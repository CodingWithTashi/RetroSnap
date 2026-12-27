import Foundation

/// A removed photo and enough about where it was to put it back.
nonisolated struct DeletedPhoto: Hashable, Sendable {
    let photo: Photo
    let index: Int
    /// The photo that sat right after it, so Undo keeps the order even if new shots arrived meanwhile.
    let olderNeighborID: Photo.ID?
}

/// The photo library, newest first.
protocol PhotoStoring: AnyObject {
    var photos: [Photo] { get }
    func photo(id: Photo.ID) -> Photo?
    func add(_ photo: Photo)
    @discardableResult func delete(id: Photo.ID) -> DeletedPhoto?
    func restore(_ deleted: DeletedPhoto)
    func setAdjustments(_ adjustments: PhotoAdjustments, for id: Photo.ID)
    /// Turns an exposed sheet into a print with these settings.
    func develop(id: Photo.ID, adjustments: PhotoAdjustments)
}

extension PhotoStoring {
    /// The finished prints and clips, newest first: everything the gallery shows.
    var prints: [Photo] {
        photos.filter { !$0.isUndeveloped }
    }

    /// The sheets waiting in the darkroom, in the order they were shot.
    var waitingSheets: [Photo] {
        photos.filter(\.isUndeveloped).reversed()
    }
}
