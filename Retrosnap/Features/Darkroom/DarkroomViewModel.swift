import Foundation
import Observation

/// The darkroom: every photo waits here as a blank sheet until it is developed by hand.
/// How long the sheet is held under decides how the print looks, and now and then light gets in.
/// There is craft beyond timing: rubbing the paper darkens it there, putting a print back under after
/// it has seen the light turns its tones over, and a finished print can be dipped in a toning bath.
@Observable
final class DarkroomViewModel {
    enum Phase: Hashable, Sendable {
        /// A blank sheet lies in the tray.
        case blank
        /// A finger holds it under and the picture is coming up.
        case developing
        /// It has been lifted out, and the light is on.
        case lifted
        /// No sheets are left.
        case done
    }

    /// A state for screenshots, which cannot hold a finger down.
    nonisolated struct Preset: Hashable, Sendable {
        var level: Double?
        var isLifted = false
        var leak = 0
        var tone = PrintTone.none
        /// How far the tones have turned over, from 0 to 1.
        var solarise = 0.0
        var burns: [Burn] = []
    }

    private(set) var phase: Phase
    private(set) var level: Double
    private(set) var currentID: Photo.ID?
    /// The leak that got into this sheet, 0 for none, and whether it stays in the print.
    private(set) var leak = 0
    private(set) var keepsLeak = true
    /// The places on this sheet that were rubbed darker.
    private(set) var burns: [Burn] = []
    /// How far along the sheet was when the light fell on it, once it has gone back under after that.
    private(set) var flashedAt: Double?
    /// The bath the lifted print has been dipped in.
    private(set) var tone = PrintTone.none
    /// The system's photo picker is up.
    var isChoosingPhotos = false
    /// Pictures chosen there are being filed as sheets.
    private(set) var isBringingIn = false

    @ObservationIgnored private let photos: any PhotoStoring
    @ObservationIgnored private let settings: any SettingsStoring
    @ObservationIgnored private let saver: PhotosSaver
    @ObservationIgnored private let feedback: FeedbackCenter
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let scheduler: any Scheduling
    @ObservationIgnored private let dayLabeler: DayLabeler
    @ObservationIgnored private let reminder: DarkroomReminder
    @ObservationIgnored private let importer: any PhotoImporting
    @ObservationIgnored private let clock: any DateProviding
    /// Draws whether light gets into a sheet: 0, or one of `PhotoAdjustments.leaks`.
    @ObservationIgnored private let drawLeak: @MainActor () -> Int
    @ObservationIgnored private var ticker: (any ScheduledWork)?
    /// Where the finger holding the sheet under last was, and how far it has moved since it came down.
    @ObservationIgnored private var lastRub: (x: Double, y: Double)?
    @ObservationIgnored private var travel = 0.0
    /// An earlier try at this sheet was given up.
    @ObservationIgnored private var startedOver = false

    init(
        photoID: Photo.ID?,
        photos: any PhotoStoring,
        settings: any SettingsStoring,
        saver: PhotosSaver,
        feedback: FeedbackCenter,
        router: AppRouter,
        toasts: ToastCenter,
        scheduler: any Scheduling,
        dayLabeler: DayLabeler,
        reminder: DarkroomReminder,
        importer: any PhotoImporting,
        clock: any DateProviding,
        drawLeak: @escaping @MainActor () -> Int,
        preset: Preset = Preset()
    ) {
        self.photos = photos
        self.settings = settings
        self.saver = saver
        self.feedback = feedback
        self.router = router
        self.toasts = toasts
        self.scheduler = scheduler
        self.dayLabeler = dayLabeler
        self.reminder = reminder
        self.importer = importer
        self.clock = clock
        self.drawLeak = drawLeak

        let sheets = photos.waitingSheets
        let first = sheets.first { $0.id == photoID } ?? sheets.first
        currentID = first?.id
        level = 0
        phase = first == nil ? .done : .blank
        if first != nil {
            leak = drawLeak()
        }
        if first != nil, let posed = preset.level {
            level = posed
            leak = preset.leak
            tone = preset.tone
            burns = preset.burns
            if preset.solarise > 0 {
                flashedAt = max(0, posed - preset.solarise * PrintDevelopment.turnover)
            }
            phase = preset.isLifted ? .lifted : .developing
        }
    }

    // MARK: What is on the bench

    var photo: Photo? {
        currentID.flatMap(photos.photo(id:))
    }

    var sheets: [Photo] {
        photos.waitingSheets
    }

    var stamp: PhotoStampText? {
        photo.map { dayLabeler.stamp(for: $0.capturedAt) }
    }

    /// The picture as it is on the paper now. A leak and a bath's colour only show once the light is on.
    var adjustments: PhotoAdjustments {
        var print = PrintDevelopment.adjustments(at: level, leak: phase == .lifted && keepsLeak ? leak : 0)
        print.burns = burns
        print.solarise = Int((PrintDevelopment.solarisation(flashedAt: flashedAt, level: level) * 100).rounded())
        print.tone = phase == .lifted ? tone : .none
        return print
    }

    var isSolarised: Bool {
        flashedAt != nil
    }

    var emergence: Double {
        phase == .lifted ? 1 : PrintDevelopment.emergence(at: level)
    }

    var hasLeak: Bool {
        phase == .lifted && leak != 0
    }

    var title: String {
        switch phase {
        case .blank:
            return "Hold the paper under"
        case .developing:
            if isSolarised { return "Turning over…" }
            return level < PrintDevelopment.trueRange.lowerBound ? "Coming up…" : "Lift it when you like it"
        case .lifted:
            let name = isSolarised ? "Solarised print" : PrintDevelopment.name(at: level)
            return hasLeak && keepsLeak ? "\(name), with a light leak" : name
        case .done:
            return "Everything is developed"
        }
    }

    var message: String {
        switch phase {
        case .blank:
            return "Lift early for a pale print, late for a dark one."
        case .developing:
            if isSolarised { return "The light got to it. Lift it again when you like it." }
            return level < 0.3 ? "Lift early for a pale print, late for a dark one." : "Rub the paper where you want it darker."
        case .lifted:
            return hasLeak ? "Light got into this one. It happens to about one sheet in five." : "No two prints come out the same."
        case .done:
            return progressText
        }
    }

    var leakTitle: String {
        keepsLeak ? "Remove the leak" : "Put the leak back"
    }

    var countText: String {
        sheets.count == 1 ? "1 sheet waiting" : "\(sheets.count) sheets waiting"
    }

    // MARK: Toning baths

    var baths: [PrintTone] {
        PrintTone.allCases
    }

    func isOnShelf(_ bath: PrintTone) -> Bool {
        bath.notesNeeded <= settings.discoveries.count
    }

    func bathLabel(_ bath: PrintTone) -> String {
        guard isOnShelf(bath) else { return "\(bath.name) bath, locked. \(notesLeftText(for: bath))" }
        return bath == .none ? "No bath" : "\(bath.name) bath"
    }

    private func notesLeftText(for bath: PrintTone) -> String {
        let left = bath.notesNeeded - settings.discoveries.count
        return left == 1 ? "1 more note" : "\(left) more notes"
    }

    func bathTapped(_ bath: PrintTone) {
        guard phase == .lifted else { return }
        guard isOnShelf(bath) else {
            toasts.show("\(notesLeftText(for: bath)) for the \(bath.name.lowercased()) bath", actionTitle: "Notebook") { [router] in
                router.push(.notebook)
            }
            return
        }
        guard bath != tone else { return }
        feedback.haptic(.tick)
        tone = bath
    }

    // MARK: The notebook

    /// Something has been written in the notebook since it was last open.
    var hasNewNotes: Bool {
        settings.discoveries.count > settings.notesSeen
    }

    var notebookLabel: String {
        hasNewNotes ? "Notebook, new notes" : "Notebook"
    }

    func notebookTapped() {
        guard phase != .developing else { return }
        router.push(.notebook)
    }

    // MARK: Films to earn

    var nextFilm: CameraStyle? {
        CameraStyle.next(afterPrints: settings.printsMade)
    }

    /// How far along the way from the last film to the next one, from 0 to 1.
    var filmProgress: Double {
        guard let nextFilm else { return 1 }
        let made = settings.printsMade
        let last = CameraStyle.unlocked(byPrints: made).map(\.printsNeeded).max() ?? 0
        return Double(made - last) / Double(nextFilm.printsNeeded - last)
    }

    var progressText: String {
        let made = settings.printsMade == 1 ? "1 print made." : "\(settings.printsMade) prints made."
        guard let nextFilm else { return "\(made) Every film is yours." }
        let left = nextFilm.printsNeeded - settings.printsMade
        return "\(made) \(left) more for \(nextFilm.name) film."
    }

    // MARK: Developing

    /// A finger has come down on the sheet, or lifted off it.
    func holding(_ isHolding: Bool) {
        isHolding ? lower() : lift()
    }

    private func lower() {
        switch phase {
        case .blank:
            break
        case .lifted:
            // Back under after it has seen the light: from here on its tones turn over.
            guard level < PrintDevelopment.latestFlash else { return }
            if flashedAt == nil {
                flashedAt = level
            }
        case .developing, .done:
            return
        }
        phase = .developing
        lastRub = nil
        travel = 0
        feedback.prepare(click: false)
        feedback.haptic(.soft)
        ticker = scheduler.every(PrintDevelopment.tick) { [weak self] in
            self?.develop()
        }
    }

    private func develop() {
        guard level < 1 else { return }
        let before = level
        level = min(1, level + PrintDevelopment.levelPerTick)
        // The fingers can tell where it is: a tick for every tenth, and a firm one as the print comes true.
        if before < PrintDevelopment.ideal, level >= PrintDevelopment.ideal {
            feedback.haptic(.firm)
        } else if Int(before * 10) != Int(level * 10) {
            feedback.haptic(.tick)
        }
    }

    private func lift() {
        guard phase == .developing else { return }
        stopTicking()
        lastRub = nil
        guard level >= PrintDevelopment.faintest else {
            level = 0
            burns = []
            phase = .blank
            return
        }
        // Put back for no more than a touch, the light has changed nothing.
        if let flashedAt, level - flashedAt < PrintDevelopment.flashSlack {
            level = flashedAt
            self.flashedAt = nil
        }
        feedback.haptic(.soft)
        phase = .lifted
    }

    /// The finger holding the sheet under is here now, in the photo's own 0...1 coordinates.
    /// Moving it over the paper works the developer in, and the picture comes up darker there.
    func rubbed(x: Double, y: Double) {
        guard phase == .developing else { return }
        defer { lastRub = (x, y) }
        guard let last = lastRub else { return }
        let distance = ((x - last.x) * (x - last.x) + (y - last.y) * (y - last.y)).squareRoot()
        travel += distance
        // A finger that only holds the paper still shifts a little; that is not rubbing.
        guard travel > PrintDevelopment.slack else { return }
        // The whole stroke is worked in, not only where it ended.
        let steps = max(1, Int((distance / Burn.reach).rounded(.up)))
        for step in 0..<steps {
            let along = (Double(step) + 0.5) / Double(steps)
            burns.rub(
                x: last.x + (x - last.x) * along, y: last.y + (y - last.y) * along,
                by: distance * Burn.rate / Double(steps)
            )
        }
    }

    /// Develops the sheet to a true print without holding it, for VoiceOver.
    func developWithoutHolding() {
        guard phase == .blank else { return }
        level = PrintDevelopment.ideal
        phase = .lifted
        feedback.haptic(.firm)
    }

    func startOverTapped() {
        guard phase == .lifted else { return }
        level = 0
        keepsLeak = true
        burns = []
        flashedAt = nil
        tone = .none
        startedOver = true
        phase = .blank
    }

    func leakTapped() {
        guard hasLeak else { return }
        feedback.haptic(.tick)
        keepsLeak.toggle()
    }

    // MARK: Finishing

    func keepTapped() {
        guard phase == .lifted, let id = currentID else { return }
        feedback.haptic(.firm)
        let made = settings.printsMade
        let noted = finish(id, with: adjustments, level: level)
        announce(since: made, noted: noted)
        next()
    }

    /// Makes a true print of every sheet at once, for whoever is in a hurry.
    func developAllTapped() {
        guard phase == .blank || phase == .lifted else { return }
        let made = settings.printsMade
        var noted: [Discovery] = []
        for sheet in sheets {
            noted += finish(sheet.id, with: PrintDevelopment.adjustments(at: PrintDevelopment.ideal), level: nil)
        }
        announce(since: made, noted: noted)
        next()
    }

    /// Files the print and saves it, and returns what it adds to the notebook, in the notebook's order.
    /// - Parameter level: How far it had developed when it was lifted, or nil when no hand held it under.
    private func finish(_ id: Photo.ID, with adjustments: PhotoAdjustments, level: Double?) -> [Discovery] {
        photos.develop(id: id, adjustments: adjustments)
        settings.printsMade += 1
        guard let print = photos.photo(id: id) else { return [] }
        saver.save(print)

        let hanging = photos.prints.filter { !$0.isVideo && !$0.isCollage }
        let made = Discovery.made(by: PrintFacts(
            level: level, adjustments: adjustments, startedOver: startedOver && level != nil,
            isBroughtIn: print.isBroughtIn, hour: clock.calendar.component(.hour, from: clock.now),
            printsMade: settings.printsMade, films: Set(hanging.map(\.camera)), tones: Set(hanging.map(\.adjustments.tone))
        ))
        let new = Discovery.allCases.filter { made.contains($0) && !settings.discoveries.contains($0) }
        settings.discoveries.formUnion(new)
        return new
    }

    /// One thing is said about what was just made: a film earned, then a bath, then a note, then where it went.
    private func announce(since made: Int, noted: [Discovery]) {
        if let film = CameraStyle.unlocked(byPrints: settings.printsMade).last(where: { $0.printsNeeded > made }) {
            toasts.show("New film: \(film.name)")
            return
        }
        guard let first = noted.first else {
            toasts.show(saver.savedText)
            return
        }
        let notes = settings.discoveries.count
        let bath = PrintTone.unlocked(byNotes: notes).last { $0.notesNeeded > notes - noted.count }
        var text = noted.count == 1 ? "Noted: \(first.title)" : "\(noted.count) new notes"
        if let bath {
            text = "New bath: \(bath.name)"
        }
        toasts.show(text, actionTitle: "Notebook") { [router] in
            router.push(.notebook)
        }
    }

    // MARK: Bringing photos in

    var bringInTitle: String {
        isBringingIn ? "Bringing them in…" : "Bring in photos"
    }

    func bringInTapped() {
        guard phase != .developing, !isBringingIn else { return }
        isChoosingPhotos = true
    }

    /// Photos were picked and the phone is fetching them, which takes a while for ones kept in iCloud.
    func fetchingChosenPhotos() {
        isBringingIn = true
    }

    /// Pictures were chosen from the Photos library. Each becomes a sheet on the film in the camera.
    /// - Parameter asked: How many were chosen; some may not have been readable.
    func chose(_ pictures: [Data], of asked: Int) {
        guard !pictures.isEmpty else {
            broughtIn([], of: asked)
            return
        }
        isBringingIn = true
        importer.makeSheets(from: pictures, film: settings.lastCamera) { [weak self] sheets in
            self?.broughtIn(sheets, of: asked)
        }
    }

    private func broughtIn(_ new: [Photo], of asked: Int) {
        isBringingIn = false
        for sheet in new {
            photos.add(sheet)
        }
        guard let first = new.first else {
            toasts.show(asked == 1 ? "Couldn’t bring that photo in" : "Couldn’t bring those photos in")
            return
        }
        if phase == .done {
            place(first.id)
        }
        toasts.show(new.count == 1 ? "1 sheet added" : "\(new.count) sheets added")
    }

    func discardTapped() {
        guard phase == .blank || phase == .lifted, let id = currentID, let deleted = photos.delete(id: id) else { return }
        next()
        toasts.show("Sheet thrown away", actionTitle: "Undo") { [weak self, photos] in
            photos.restore(deleted)
            self?.returned(id)
        }
    }

    /// A thrown away sheet is back; if the bench was empty it goes straight into the tray.
    private func returned(_ id: Photo.ID) {
        if phase == .done {
            pick(id)
        }
    }

    func pick(_ id: Photo.ID) {
        guard phase != .developing, id != currentID else { return }
        place(id)
    }

    private func next() {
        place(sheets.first?.id)
    }

    private func place(_ id: Photo.ID?) {
        currentID = id
        level = 0
        keepsLeak = true
        burns = []
        flashedAt = nil
        tone = .none
        startedOver = false
        leak = id == nil ? 0 : drawLeak()
        phase = id == nil ? .done : .blank
    }

    // MARK: Leaving

    func printsTapped() {
        router.returnToGallery()
    }

    func closeTapped() {
        router.returnToCamera()
        guard !sheets.isEmpty, !settings.hasOfferedReminder, !settings.darkroomReminder else { return }
        settings.hasOfferedReminder = true
        toasts.show("Your sheets will wait", actionTitle: "Remind me") { [reminder] in
            reminder.turnOn()
        }
    }

    func disappeared() {
        stopTicking()
        if phase == .developing {
            level = 0
            burns = []
            flashedAt = nil
            phase = .blank
        }
    }

    private func stopTicking() {
        ticker?.cancel()
        ticker = nil
    }
}
