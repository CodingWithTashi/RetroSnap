import Foundation

protocol SettingsStoring: AnyObject {
    var saveToPhotos: Bool { get set }
    /// Tag each shot with where it was taken. Off until the user turns it on.
    var locationOnPhotos: Bool { get set }
    var shutterSound: Bool { get set }
    var haptics: Bool { get set }
    var videoQuality: String { get }
    var versionText: String { get }
    /// The printer jobs go to, once one has been chosen.
    var printer: SavedPrinter? { get set }
    /// The camera the app opens on.
    var lastCamera: CameraStyle { get set }
    var flash: FlashMode { get set }
    var isTimerOn: Bool { get set }
    /// Onboarding has been finished once and is not shown again.
    var hasCompletedOnboarding: Bool { get set }
    /// "Not now" was chosen on the Photos screen, so the system has not been asked yet.
    var hasDeclinedPhotoLibrary: Bool { get set }
    /// The first-launch camera strip has been dismissed.
    var hasSeenCameraIntro: Bool { get set }
    /// The result screen has already taught where photos go.
    var hasTakenFirstPhoto: Bool { get set }
    /// Photos wait in the darkroom until they are developed. Off, they are finished as they are taken.
    var developsByHand: Bool { get set }
    /// How many prints have been made in the darkroom. Films are earned with them.
    var printsMade: Int { get set }
    /// One notification the evening after, while sheets are waiting. Off until the user turns it on.
    var darkroomReminder: Bool { get set }
    /// The reminder has been offered once and is not offered again.
    var hasOfferedReminder: Bool { get set }
    /// What has been written in the darkroom notebook. Toning baths are earned with it.
    var discoveries: Set<Discovery> { get set }
    /// How many notebook entries had been found when the notebook was last open.
    var notesSeen: Int { get set }
}
