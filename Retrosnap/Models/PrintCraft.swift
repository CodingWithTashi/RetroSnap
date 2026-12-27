import Foundation

/// A place on the print that was rubbed in the tray, so the picture came up darker there.
/// `x` and `y` run from 0 to 1 across the photo, from its top-left corner.
nonisolated struct Burn: Hashable, Sendable, Codable {
    var x: Double
    var y: Double
    /// How dark, from 0 to 1.
    var amount: Double

    /// How far a rubbed place reaches, as a share of the photo's width.
    static let radius = 0.26
    /// The darkest a single place gets: the opacity of `hex` at its centre.
    static let strength = 0.4
    /// Warm black, the colour paper goes when it is worked hard.
    static let hex: UInt32 = 0x140A00
    /// Rubbing closer than this to a place already there darkens that one.
    static let reach = 0.09
    /// A print keeps this many; rubbing anywhere else works into the nearest.
    static let limit = 24
    /// How much darker a place gets for each width of the photo the finger travels over it.
    static let rate = 1.0
}

extension Array where Element == Burn {
    /// A finger rubbed the paper here: the place already there gets darker, or a new one starts.
    nonisolated mutating func rub(x: Double, y: Double, by amount: Double) {
        guard amount > 0 else { return }
        let x = Swift.min(1, Swift.max(0, x))
        let y = Swift.min(1, Swift.max(0, y))
        func distance(_ burn: Burn) -> Double {
            ((burn.x - x) * (burn.x - x) + (burn.y - y) * (burn.y - y)).squareRoot()
        }
        let nearest = indices.min { distance(self[$0]) < distance(self[$1]) }
        if let nearest, distance(self[nearest]) <= Burn.reach || count >= Burn.limit {
            self[nearest].amount = Swift.min(1, self[nearest].amount + amount)
        } else {
            append(Burn(x: x, y: y, amount: Swift.min(1, amount)))
        }
    }

    /// How much rubbing the print has had altogether.
    nonisolated var total: Double {
        reduce(0) { $0 + $1.amount }
    }
}

/// The bath a finished print is dipped in, which changes the colour of its silver.
/// Raw values are on disk, so they never change.
nonisolated enum PrintTone: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case none
    case sepia
    case selenium
    case gold
    case iron
    case copper

    var id: String { rawValue }

    var name: String {
        switch self {
        case .none: "Plain"
        case .sepia: "Sepia"
        case .selenium: "Selenium"
        case .gold: "Gold"
        case .iron: "Iron blue"
        case .copper: "Copper"
        }
    }

    /// The number the shader knows this bath by. See `rs_tone` in RetroLook.metal.
    var kind: Int {
        switch self {
        case .none: 0
        case .sepia: 1
        case .selenium: 2
        case .gold: 3
        case .iron: 4
        case .copper: 5
        }
    }

    /// The colour of the bath in its bottle: what the print's shadows turn.
    var bottleHex: UInt32 {
        switch self {
        case .none: 0x8A8A84
        case .sepia: 0x9A6A34
        case .selenium: 0x7A4A72
        case .gold: 0x3E5F8F
        case .iron: 0x1F5FC4
        case .copper: 0xC25A3C
        }
    }

    /// How many notebook entries it takes before this bath is on the shelf.
    var notesNeeded: Int {
        switch self {
        case .none, .sepia: 0
        case .selenium: 3
        case .gold: 6
        case .iron: 9
        case .copper: 12
        }
    }

    /// The baths that colour a print, without the plain one.
    static let baths: [PrintTone] = allCases.filter { $0 != .none }

    static func unlocked(byNotes notes: Int) -> [PrintTone] {
        allCases.filter { $0.notesNeeded <= notes }
    }

    /// The next bath to be earned, or nil once every one is on the shelf.
    static func next(afterNotes notes: Int) -> PrintTone? {
        allCases.filter { $0.notesNeeded > notes }.min { $0.notesNeeded < $1.notesNeeded }
    }
}
