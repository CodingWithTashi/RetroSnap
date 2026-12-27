import Foundation

/// The five edit sliders. Ranges match the Edit screen: 0...100 for effect and grain, -50...50 for the rest.
nonisolated struct PhotoAdjustments: Hashable, Sendable, Codable {
    var intensity = 100
    var grain = 50
    var exposure = 0
    var contrast = 0
    var warmth = 0
    /// Which light leak crept in while the print was made; 0 is none. See `rs_lightLeak` in RetroLook.metal.
    var leak = 0

    /// The leaks there are to get.
    static let leaks = 1...3

    static let neutral = PhotoAdjustments()

    /// What "hold to compare" shows: the photo with no look and no edits.
    static let original = PhotoAdjustments(intensity: 0, grain: 0)
}

extension PhotoAdjustments {
    /// Libraries saved before light leaks have no `leak`.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            intensity: try values.decode(Int.self, forKey: .intensity),
            grain: try values.decode(Int.self, forKey: .grain),
            exposure: try values.decode(Int.self, forKey: .exposure),
            contrast: try values.decode(Int.self, forKey: .contrast),
            warmth: try values.decode(Int.self, forKey: .warmth),
            leak: try values.decodeIfPresent(Int.self, forKey: .leak) ?? 0
        )
    }
}
