#if DEBUG
import Foundation

/// The 13 photos the mock library starts with: four today, five yesterday, four a week ago.
/// Their ids and days are the prototype's; the pictures are the app's own, and the older ones are on
/// the films that are earned, so the library shows what those look like.
enum SeedData {
    static func photos(clock: any DateProviding) -> [Photo] {
        let seed: [(id: String, picture: SamplePicture, camera: CameraStyle, daysAgo: Int)] = [
            ("s1", .lake, .film, 0), ("s2", .cake, .disposable, 0), ("s3", .flowers, .instant, 0),
            ("s4", .funfair, .camcorder, 0),
            ("s5", .coffee, .film, 1), ("s6", .rain, .nocturne, 1), ("s7", .friends, .digicam, 1),
            ("s8", .turntable, .instant, 1), ("s9", .wagon, .attic, 1),
            ("s10", .desert, .camcorder, 7), ("s11", .horse, .tintype, 7), ("s12", .tram, .nightBus, 7),
            ("s13", .dog, .instant, 7),
        ]
        return seed.map { item in
            Photo(
                id: item.id,
                image: .photo(item.picture),
                camera: item.camera,
                capturedAt: clock.calendar.date(byAdding: .day, value: -item.daysAgo, to: clock.now) ?? clock.now
            )
        }
    }

    /// The photos already picked on the "Arrange" board, in cell order.
    static let arrangeBoardPicks: [Photo.ID] = ["s1", "s3", "s2"]

    /// The clip shown on the "Video result" board.
    static func sampleVideo(clock: any DateProviding) -> Photo {
        Photo(id: "s1", image: .photo(.funfair), camera: .camcorder, capturedAt: clock.now, videoSeconds: 24)
    }
}

/// A clock stopped at one moment.
struct FixedClock: DateProviding {
    let now: Date
    let calendar: Calendar

    /// 11 October 2026, 4:12 PM: the moment every stamp in the design shows.
    static var design: FixedClock {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 11, hour: 16, minute: 12)) ?? Date()
        return FixedClock(now: now, calendar: calendar)
    }
}
#endif
