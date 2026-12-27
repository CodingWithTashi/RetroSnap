import Foundation

/// Something found out at the tray and written down in the darkroom notebook.
/// Raw values are on disk, so they never change. The notebook lists them in this order.
nonisolated enum Discovery: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case firstPrint
    case truePrint
    case ghost
    case midnight
    case lightLeak
    case secondThoughts
    case burnedIn
    case turnedOver
    case firstBath
    case kitchenSink
    case broughtIn
    case nightShift
    case sixFilms
    case fullRoll
    case everyBath
    case onFilm

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstPrint: "First print"
        case .truePrint: "True to life"
        case .ghost: "Ghost"
        case .midnight: "Midnight"
        case .lightLeak: "Happy accident"
        case .secondThoughts: "Second thoughts"
        case .burnedIn: "Burned in"
        case .turnedOver: "Turned over"
        case .firstBath: "First bath"
        case .kitchenSink: "Everything at once"
        case .broughtIn: "From the shoebox"
        case .nightShift: "Night shift"
        case .sixFilms: "Six films"
        case .fullRoll: "A full roll"
        case .everyBath: "Every bath"
        case .onFilm: "On film"
        }
    }

    /// How it is found. Read before, it is a hint; read after, it is what was done.
    var text: String {
        switch self {
        case .firstPrint: "Keep a print you developed."
        case .truePrint: "Lift a print the moment it comes true."
        case .ghost: "Lift a print when it has barely appeared."
        case .midnight: "Leave a print in until it is nearly black."
        case .lightLeak: "Keep a print the light got into."
        case .secondThoughts: "Start a print over, then keep the next try."
        case .burnedIn: "Rub the paper while it develops, to darken part of it."
        case .turnedOver: "Lift a print early, then hold it under again."
        case .firstBath: "Dip a finished print in a toning bath."
        case .kitchenSink: "Burn in, turn over and tone a single print."
        case .broughtIn: "Develop a photo brought in from your library."
        case .nightShift: "Develop a print after ten at night."
        case .sixFilms: "Hang prints from six different films."
        case .fullRoll: "Make thirty-six prints."
        case .everyBath: "Hang a print from each of the five baths."
        case .onFilm: "Share the film of a print coming up."
        }
    }

    /// The hours that count as the night shift.
    static func isNight(hour: Int) -> Bool {
        hour >= 22 || hour < 4
    }

    /// Everything this print is an example of, whether or not it has been found before.
    static func made(by print: PrintFacts) -> Set<Discovery> {
        var found: Set<Discovery> = [.firstPrint]
        let craft = print.adjustments
        let isBurned = craft.burns.total >= 0.5
        let isTurned = craft.solarise >= 40
        let isToned = craft.tone != .none

        if let level = print.level {
            // Only what a hand did at the tray counts for these.
            if PrintDevelopment.trueRange.contains(level), !isTurned { found.insert(.truePrint) }
            if level < 0.4 { found.insert(.ghost) }
            if level >= 0.93 { found.insert(.midnight) }
            if print.startedOver { found.insert(.secondThoughts) }
            if isNight(hour: print.hour) { found.insert(.nightShift) }
        }
        if craft.leak != 0 { found.insert(.lightLeak) }
        if isBurned { found.insert(.burnedIn) }
        if isTurned { found.insert(.turnedOver) }
        if isToned { found.insert(.firstBath) }
        if isBurned, isTurned, isToned { found.insert(.kitchenSink) }
        if print.isBroughtIn { found.insert(.broughtIn) }
        if print.films.count >= 6 { found.insert(.sixFilms) }
        if print.printsMade >= 36 { found.insert(.fullRoll) }
        if print.tones.isSuperset(of: PrintTone.baths) { found.insert(.everyBath) }
        return found
    }
}

/// What the notebook needs to know about a print as it is kept.
nonisolated struct PrintFacts: Hashable, Sendable {
    /// How far it had developed when it was lifted, or nil when it was developed without being held.
    var level: Double?
    var adjustments = PhotoAdjustments.neutral
    /// An earlier try at this sheet was given up.
    var startedOver = false
    /// It came from the Photos library, not from the camera.
    var isBroughtIn = false
    /// The hour of the day it was made, 0...23.
    var hour = 12
    /// How many prints have been made, this one included.
    var printsMade = 1
    /// The films and baths among the prints hanging in the gallery, this one included.
    var films: Set<CameraStyle> = []
    var tones: Set<PrintTone> = []
}
