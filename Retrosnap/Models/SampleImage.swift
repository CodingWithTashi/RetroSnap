import Foundation

/// The pictures that come with the app. They were made for it, with no one in them who could be known,
/// so every one can be shown anywhere the app is.
nonisolated enum SamplePicture: String, CaseIterable, Sendable {
    // One for each film, chosen to show what that film does.
    case lake, cake, flowers, friends, funfair, rain, horse, botanical, tram, wagon, desert
    // More for the seeded library, in debug builds only.
    case coffee, dog, turntable
}

/// A picture in the asset catalog: the full-size asset and its grid thumbnail.
nonisolated struct SampleImage: Hashable, Sendable, Codable {
    let full: String
    let thumbnail: String

    /// One of the 3:4 sample pictures.
    static func photo(_ picture: SamplePicture) -> SampleImage {
        SampleImage(full: "photo-\(picture.rawValue)", thumbnail: "photo-\(picture.rawValue)-thumb")
    }

    /// The first sheet, which the welcome screen has the user develop.
    static let welcomeHero = SampleImage(full: "hero-welcome", thumbnail: "hero-welcome")

    /// Square crops used by the "How it works" cards.
    static func tile(_ picture: SamplePicture) -> SampleImage {
        SampleImage(full: "tile-\(picture.rawValue)", thumbnail: "tile-\(picture.rawValue)")
    }
}
