import Foundation

/// What time in the tray does to a print. `level` runs from 0, blank paper, to 1, as dark as it gets.
nonisolated enum PrintDevelopment {
    /// Where the print matches what the viewfinder showed.
    static let ideal = 0.7
    /// The stretch either side of it that counts as a true print.
    static let trueRange = 0.62...0.8
    /// Lifted before this, the paper is still blank and goes back in.
    static let faintest = 0.12

    /// How long the paper is held under to get from blank to black.
    static let duration = Duration.seconds(5)
    static let tick = Duration.milliseconds(33)
    static let levelPerTick = tick / duration

    /// A print that has seen the light can go back under only while there is this much left to develop.
    static let latestFlash = 0.94
    /// How much further a flashed print has to develop before its tones have turned over completely.
    static let turnover = 0.16
    /// Put back under for less than this, a fifth of a second, the light has changed nothing: a lifted print
    /// that is only tapped stays as it was.
    static let flashSlack = 0.04
    /// A finger has to travel this far, in widths of the photo, before it counts as rubbing and not as holding.
    static let slack = 0.07

    /// Lifted early, a print is pale, soft and smooth; left in, it goes dark, hard and grainy.
    static func adjustments(at level: Double, leak: Int = 0) -> PhotoAdjustments {
        let level = min(1, max(0, level))
        let distance = level < ideal ? (level - ideal) / (ideal - faintest) : (level - ideal) / (1 - ideal)
        let pull = max(-1, distance)
        return PhotoAdjustments(
            intensity: 100,
            grain: 50 + Int((pull * 20).rounded()),
            exposure: Int((pull * -16).rounded()),
            contrast: Int((pull * 22).rounded()),
            warmth: Int((pull * -6).rounded()),
            leak: leak
        )
    }

    /// How far a print flashed at one level has turned over by another, from 0 to 1.
    static func solarisation(flashedAt flash: Double?, level: Double) -> Double {
        guard let flash else { return 0 }
        return min(1, max(0, (level - flash) / turnover))
    }

    /// How much of the picture has come up on the paper, from 0 to 1.
    static func emergence(at level: Double) -> Double {
        let t = min(1, max(0, level / 0.55))
        return t * t * (3 - 2 * t)
    }

    static func name(at level: Double) -> String {
        switch level {
        case ..<0.4: "Faint print"
        case ..<trueRange.lowerBound: "Soft print"
        case trueRange: "True print"
        case ..<0.93: "Rich print"
        default: "Deep print"
        }
    }
}
