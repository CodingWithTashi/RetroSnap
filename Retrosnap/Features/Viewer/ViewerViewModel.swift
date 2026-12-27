import Foundation
import Observation

/// One photo full screen, with swiping to its neighbours. A clip plays in place when it is tapped.
@Observable
final class ViewerViewModel {
    private(set) var currentID: Photo.ID

    @ObservationIgnored private let photos: any PhotoStoring
    @ObservationIgnored private let player: any ClipPlaying
    @ObservationIgnored private let sharing: any PhotoSharing
    @ObservationIgnored private let settings: any SettingsStoring
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let dayLabeler: DayLabeler

    init(
        photoID: Photo.ID,
        photos: any PhotoStoring,
        player: any ClipPlaying,
        sharing: any PhotoSharing,
        settings: any SettingsStoring,
        router: AppRouter,
        toasts: ToastCenter,
        dayLabeler: DayLabeler
    ) {
        currentID = photoID
        self.photos = photos
        self.player = player
        self.sharing = sharing
        self.settings = settings
        self.router = router
        self.toasts = toasts
        self.dayLabeler = dayLabeler
    }

    var photo: Photo? {
        photos.photo(id: currentID)
    }

    var title: String {
        photo.map { dayLabeler.label(for: $0.capturedAt) } ?? ""
    }

    var subtitle: String {
        guard let photo else { return "" }
        guard !photo.isCollage else { return "Collage" }
        return photo.camera.name + (photo.isVideo ? " · Video" : "")
    }

    var isInstant: Bool {
        photo?.camera == .instant
    }

    var stamp: PhotoStampText? {
        photo.map { dayLabeler.stamp(for: $0.capturedAt) }
    }

    // MARK: Playing a clip

    /// This clip's movie is open in the player, playing or paused.
    private var isMovieOpen: Bool {
        guard let videoFile = photo?.videoFile else { return false }
        return player.openFile == videoFile
    }

    /// What the screen draws: the photo, a clip's first frame, or the movie once it has been started.
    var picture: PhotoImage? {
        isMovieOpen ? .live : photo?.image
    }

    /// The play badge and clip length, hidden while the movie runs.
    var badgeText: String? {
        isMovieOpen && player.isPlaying ? nil : photo?.videoDurationText
    }

    /// The movie's frames, for the picture to draw.
    var movieFrames: FrameFeed {
        player.frames
    }

    /// A tap plays a clip where it sits; another pauses it.
    func photoTapped() {
        guard let videoFile = photo?.videoFile else { return }
        if isMovieOpen, player.isPlaying {
            player.pause()
        } else {
            player.play(videoFile)
        }
    }

    // MARK: The film of it developing

    /// A print can be shared as a short film of itself coming up in the tray. A clip or a collage cannot.
    var canShareReel: Bool {
        guard let photo else { return false }
        return !photo.isVideo && !photo.isCollage
    }

    func reelTapped() {
        guard canShareReel, let photo else { return }
        player.stop()
        sharing.shareReel(photo)
        settings.discoveries.insert(.onFilm)
    }

    // MARK: Moving on

    /// Swiping left shows the next (older) photo, right the previous one. Stops at both ends.
    func swiped(_ direction: SwipeDirection) {
        let all = photos.prints
        guard let index = all.firstIndex(where: { $0.id == currentID }) else { return }
        let target = index + (direction == .left ? 1 : -1)
        guard all.indices.contains(target) else { return }
        player.stop()
        currentID = all[target].id
    }

    func backTapped() {
        player.stop()
        router.back()
    }

    func perform(_ action: PhotoAction) {
        player.stop()
        switch action {
        case .share:
            photo.map(sharing.share)
        case .edit:
            router.push(.edit(currentID))
        case .print:
            router.push(.print(currentID))
        case .collage:
            router.push(.collage(seed: currentID))
        case .delete:
            guard let deleted = photos.delete(id: currentID) else { return }
            router.returnToGallery()
            toasts.show("Photo deleted", actionTitle: "Undo") { [photos] in
                photos.restore(deleted)
            }
        }
    }
}
