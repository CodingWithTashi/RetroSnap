import Foundation

/// The cameras: five that are there from the start, then the films earned by making prints.
/// Raw values are on disk, so they never change.
nonisolated enum CameraStyle: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case film
    case disposable = "disp"
    case instant = "inst"
    case digicam = "digi"
    case camcorder = "vhs"
    case nocturne = "noct"
    case tintype = "tint"
    case blueprint = "blue"
    case nightBus = "bus"
    case attic
    case ember

    var id: String { rawValue }

    var name: String {
        switch self {
        case .film: "35mm Film"
        case .disposable: "Disposable"
        case .instant: "Instant"
        case .digicam: "Digicam"
        case .camcorder: "Camcorder"
        case .nocturne: "Nocturne"
        case .tintype: "Tintype"
        case .blueprint: "Blueprint"
        case .nightBus: "Night Bus"
        case .attic: "Attic Roll"
        case .ember: "Ember"
        }
    }

    var badge: String {
        switch self {
        case .film: "Golden"
        case .disposable: "Flash"
        case .instant: "Square"
        case .digicam: "Date stamp"
        case .camcorder: "Home video"
        case .nocturne: "Black & white"
        case .tintype: "1870s plate"
        case .blueprint: "Sun print"
        case .nightBus: "City lights"
        case .attic: "Long expired"
        case .ember: "Red film"
        }
    }

    var summary: String {
        switch self {
        case .film: "Golden tones, fine grain and soft edges. The classic everyday look."
        case .disposable: "Bright on-camera flash, warm grain, a little overexposed. Made for nights out."
        case .instant: "Soft, faded square prints in a white frame, like they just slid out of the camera."
        case .digicam: "Crisp early-2000s digital with a cool cast and an orange date in the corner."
        case .camcorder: "Fuzzy home-video color with scanlines and an on-screen timestamp."
        case .nocturne: "Black and white, pushed hard. Deep shadows and heavy grain."
        case .tintype: "A plate from the 1870s. Dark, brown and soft at the edges."
        case .blueprint: "Printed in the sun, in Prussian blue and white. Made for leaves, lace and sky."
        case .nightBus: "Teal shadows and glowing edges. Made for street lights and wet windows."
        case .attic: "A roll found in a shoebox. Pink, faded and full of grain."
        case .ember: "Film loaded back to front. Everything glows red and gold."
        }
    }

    /// First sentence of the summary, shown under the name in the camera strip.
    var shortSummary: String {
        let first = summary.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
        return first + "."
    }

    /// Accent used only on this camera's card bar, badge and chip ring.
    var accentHex: UInt32 {
        switch self {
        case .film: 0xF2A33A
        case .disposable: 0xF5C84B
        case .instant: 0xF4A99B
        case .digicam: 0x6FA8FF
        case .camcorder: 0xFF5A4E
        case .nocturne: 0xD9D9D2
        case .tintype: 0xB08D6A
        case .blueprint: 0x4F8FE8
        case .nightBus: 0x3FC6B4
        case .attic: 0xE98BBE
        case .ember: 0xFF7038
        }
    }

    /// `color-mix(in oklab, accent 14%, #17211C)` from the carousel cards, precomputed.
    var cardTintHex: UInt32 {
        switch self {
        case .film: 0x323223
        case .disposable: 0x323625
        case .instant: 0x32322C
        case .digicam: 0x223237
        case .camcorder: 0x362B23
        case .nocturne: 0x2E3732
        case .tintype: 0x2A2F26
        case .blueprint: 0x1E2F35
        case .nightBus: 0x1F352E
        case .attic: 0x312F30
        case .ember: 0x352D22
        }
    }

    /// The picture that shows what this film does: each has one of its own, of the kind of thing it is good at.
    var sample: SampleImage {
        switch self {
        case .film: .photo(.lake)
        case .disposable: .photo(.cake)
        case .instant: .photo(.flowers)
        case .digicam: .photo(.friends)
        case .camcorder: .photo(.funfair)
        case .nocturne: .photo(.rain)
        case .tintype: .photo(.horse)
        case .blueprint: .photo(.botanical)
        case .nightBus: .photo(.tram)
        case .attic: .photo(.wagon)
        case .ember: .photo(.desert)
        }
    }

    /// How many prints have to be made before this film can be used. The first six are free to use at once.
    var printsNeeded: Int {
        switch self {
        case .film, .disposable, .instant, .digicam, .camcorder, .nocturne: 0
        case .tintype: 3
        case .blueprint: 8
        case .nightBus: 15
        case .attic: 24
        case .ember: 36
        }
    }

    /// The films someone who has made this many prints can use.
    static func unlocked(byPrints prints: Int) -> [CameraStyle] {
        allCases.filter { $0.printsNeeded <= prints }
    }

    /// The next film to be earned, or nil once every one is.
    static func next(afterPrints prints: Int) -> CameraStyle? {
        allCases.filter { $0.printsNeeded > prints }.min { $0.printsNeeded < $1.printsNeeded }
    }

    /// The camera `offset` steps away among `cameras`, wrapping around both ends.
    func stepped(by offset: Int, in cameras: [CameraStyle]) -> CameraStyle {
        guard !cameras.isEmpty else { return self }
        let index = cameras.firstIndex(of: self) ?? 0
        return cameras[((index + offset) % cameras.count + cameras.count) % cameras.count]
    }
}
