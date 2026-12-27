import Foundation

/// The five edit sliders, and what was done to the print in the darkroom.
/// Slider ranges match the Edit screen: 0...100 for effect and grain, -50...50 for the rest.
nonisolated struct PhotoAdjustments: Hashable, Sendable, Codable {
    var intensity = 100
    var grain = 50
    var exposure = 0
    var contrast = 0
    var warmth = 0
    /// Which light leak crept in while the print was made; 0 is none. See `rs_lightLeak` in RetroLook.metal.
    var leak = 0
    /// The places that were rubbed darker in the tray.
    var burns: [Burn] = []
    /// How far the tones turned over when light fell on the half-developed print, 0...100.
    var solarise = 0
    /// The bath the finished print was dipped in.
    var tone = PrintTone.none

    /// The leaks there are to get.
    static let leaks = 1...3

    static let neutral = PhotoAdjustments()

    /// What "hold to compare" shows: the photo with no look and no edits.
    static let original = PhotoAdjustments(intensity: 0, grain: 0)
}

extension PhotoAdjustments {
    /// The sliders with everything that was done to the print in the darkroom left as it is.
    nonisolated func keepingCraft(of print: PhotoAdjustments) -> PhotoAdjustments {
        var copy = self
        copy.leak = print.leak
        copy.burns = print.burns
        copy.solarise = print.solarise
        copy.tone = print.tone
        return copy
    }

    /// Something was done to this print by hand beyond timing it.
    nonisolated var hasCraft: Bool {
        leak != 0 || !burns.isEmpty || solarise != 0 || tone != .none
    }

    /// Libraries saved before the darkroom had its craft have no leak, burns, solarising or tone.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            intensity: try values.decode(Int.self, forKey: .intensity),
            grain: try values.decode(Int.self, forKey: .grain),
            exposure: try values.decode(Int.self, forKey: .exposure),
            contrast: try values.decode(Int.self, forKey: .contrast),
            warmth: try values.decode(Int.self, forKey: .warmth),
            leak: try values.decodeIfPresent(Int.self, forKey: .leak) ?? 0,
            burns: try values.decodeIfPresent([Burn].self, forKey: .burns) ?? [],
            solarise: try values.decodeIfPresent(Int.self, forKey: .solarise) ?? 0,
            tone: try values.decodeIfPresent(PrintTone.self, forKey: .tone) ?? .none
        )
    }
}
