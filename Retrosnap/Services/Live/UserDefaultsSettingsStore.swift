import Foundation
import Observation

/// Settings that survive a relaunch, kept in the user defaults.
@Observable
final class UserDefaultsSettingsStore: SettingsStoring {
    private enum Key {
        static let saveToPhotos = "saveToPhotos"
        static let locationOnPhotos = "locationOnPhotos"
        static let shutterSound = "shutterSound"
        static let haptics = "haptics"
        static let printer = "printer"
        static let lastCamera = "lastCamera"
        static let flash = "flash"
        static let isTimerOn = "isTimerOn"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let hasDeclinedPhotoLibrary = "hasDeclinedPhotoLibrary"
        static let hasSeenCameraIntro = "hasSeenCameraIntro"
        static let hasTakenFirstPhoto = "hasTakenFirstPhoto"
        static let developsByHand = "developsByHand"
        static let printsMade = "printsMade"
        static let darkroomReminder = "darkroomReminder"
        static let hasOfferedReminder = "hasOfferedReminder"
        static let discoveries = "discoveries"
        static let notesSeen = "notesSeen"
    }

    var saveToPhotos: Bool { didSet { defaults.set(saveToPhotos, forKey: Key.saveToPhotos) } }
    var locationOnPhotos: Bool { didSet { defaults.set(locationOnPhotos, forKey: Key.locationOnPhotos) } }
    var shutterSound: Bool { didSet { defaults.set(shutterSound, forKey: Key.shutterSound) } }
    var haptics: Bool { didSet { defaults.set(haptics, forKey: Key.haptics) } }
    let videoQuality = "1080p"
    let versionText: String
    var printer: SavedPrinter? { didSet { defaults.set(try? JSONEncoder().encode(printer), forKey: Key.printer) } }
    var lastCamera: CameraStyle { didSet { defaults.set(lastCamera.rawValue, forKey: Key.lastCamera) } }
    var flash: FlashMode { didSet { defaults.set(flash.rawValue, forKey: Key.flash) } }
    var isTimerOn: Bool { didSet { defaults.set(isTimerOn, forKey: Key.isTimerOn) } }
    var hasCompletedOnboarding: Bool { didSet { defaults.set(hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding) } }
    var hasDeclinedPhotoLibrary: Bool { didSet { defaults.set(hasDeclinedPhotoLibrary, forKey: Key.hasDeclinedPhotoLibrary) } }
    var hasSeenCameraIntro: Bool { didSet { defaults.set(hasSeenCameraIntro, forKey: Key.hasSeenCameraIntro) } }
    var hasTakenFirstPhoto: Bool { didSet { defaults.set(hasTakenFirstPhoto, forKey: Key.hasTakenFirstPhoto) } }
    var developsByHand: Bool { didSet { defaults.set(developsByHand, forKey: Key.developsByHand) } }
    var printsMade: Int { didSet { defaults.set(printsMade, forKey: Key.printsMade) } }
    var darkroomReminder: Bool { didSet { defaults.set(darkroomReminder, forKey: Key.darkroomReminder) } }
    var hasOfferedReminder: Bool { didSet { defaults.set(hasOfferedReminder, forKey: Key.hasOfferedReminder) } }
    var discoveries: Set<Discovery> {
        didSet { defaults.set(discoveries.map(\.rawValue).sorted(), forKey: Key.discoveries) }
    }
    var notesSeen: Int { didSet { defaults.set(notesSeen, forKey: Key.notesSeen) } }

    @ObservationIgnored private let defaults: UserDefaults

    /// - Parameter appVersion: The marketing version, "1.2"; read from the app bundle unless a test supplies one.
    init(
        defaults: UserDefaults = .standard,
        appVersion: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    ) {
        self.defaults = defaults
        // These toggles are on until the user turns them off.
        saveToPhotos = defaults.object(forKey: Key.saveToPhotos) as? Bool ?? true
        shutterSound = defaults.object(forKey: Key.shutterSound) as? Bool ?? true
        haptics = defaults.object(forKey: Key.haptics) as? Bool ?? true
        developsByHand = defaults.object(forKey: Key.developsByHand) as? Bool ?? true
        printsMade = defaults.integer(forKey: Key.printsMade)
        darkroomReminder = defaults.bool(forKey: Key.darkroomReminder)
        hasOfferedReminder = defaults.bool(forKey: Key.hasOfferedReminder)
        discoveries = Set((defaults.stringArray(forKey: Key.discoveries) ?? []).compactMap(Discovery.init(rawValue:)))
        notesSeen = defaults.integer(forKey: Key.notesSeen)
        locationOnPhotos = defaults.bool(forKey: Key.locationOnPhotos)
        versionText = appVersion.map { "Version \($0)" } ?? ""
        printer = defaults.data(forKey: Key.printer).flatMap { try? JSONDecoder().decode(SavedPrinter.self, from: $0) }
        lastCamera = defaults.string(forKey: Key.lastCamera).flatMap(CameraStyle.init(rawValue:)) ?? .film
        flash = defaults.string(forKey: Key.flash).flatMap(FlashMode.init(rawValue:)) ?? .auto
        isTimerOn = defaults.bool(forKey: Key.isTimerOn)
        hasCompletedOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
        hasDeclinedPhotoLibrary = defaults.bool(forKey: Key.hasDeclinedPhotoLibrary)
        hasSeenCameraIntro = defaults.bool(forKey: Key.hasSeenCameraIntro)
        hasTakenFirstPhoto = defaults.bool(forKey: Key.hasTakenFirstPhoto)
    }
}
