import Foundation
import Observation

/// The darkroom: every photo waits here as a blank sheet until it is developed by hand.
/// How long the sheet is held under decides how the print looks, and now and then light gets in.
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
    }

    private(set) var phase: Phase
    private(set) var level: Double
    private(set) var currentID: Photo.ID?
    /// The leak that got into this sheet, 0 for none, and whether it stays in the print.
    private(set) var leak = 0
    private(set) var keepsLeak = true

    @ObservationIgnored private let photos: any PhotoStoring
    @ObservationIgnored private let settings: any SettingsStoring
    @ObservationIgnored private let saver: PhotosSaver
    @ObservationIgnored private let feedback: FeedbackCenter
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let scheduler: any Scheduling
    @ObservationIgnored private let dayLabeler: DayLabeler
    @ObservationIgnored private let reminder: DarkroomReminder
    /// Draws whether light gets into a sheet: 0, or one of `PhotoAdjustments.leaks`.
    @ObservationIgnored private let drawLeak: @MainActor () -> Int
    @ObservationIgnored private var ticker: (any ScheduledWork)?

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

    /// The picture as it is on the paper now. A leak only shows once the light is on.
    var adjustments: PhotoAdjustments {
        PrintDevelopment.adjustments(at: level, leak: phase == .lifted && keepsLeak ? leak : 0)
    }

    var emergence: Double {
        phase == .lifted ? 1 : PrintDevelopment.emergence(at: level)
    }

    var hasLeak: Bool {
        phase == .lifted && leak != 0
    }

    var title: String {
        switch phase {
        case .blank: "Hold the paper under"
        case .developing: level < PrintDevelopment.trueRange.lowerBound ? "Coming up…" : "Lift it when you like it"
        case .lifted: hasLeak && keepsLeak ? "\(PrintDevelopment.name(at: level)), with a light leak" : PrintDevelopment.name(at: level)
        case .done: "Everything is developed"
        }
    }

    var message: String {
        switch phase {
        case .blank, .developing: "Lift early for a pale print, late for a dark one."
        case .lifted: hasLeak ? "Light got into this one. It happens to about one sheet in five." : "No two prints come out the same."
        case .done: progressText
        }
    }

    var leakTitle: String {
        keepsLeak ? "Remove the leak" : "Put the leak back"
    }

    var countText: String {
        sheets.count == 1 ? "1 sheet waiting" : "\(sheets.count) sheets waiting"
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
        guard phase == .blank else { return }
        phase = .developing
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
        guard level >= PrintDevelopment.faintest else {
            level = 0
            phase = .blank
            return
        }
        feedback.haptic(.soft)
        phase = .lifted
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
        finish(id, with: adjustments)
        announce(since: made)
        next()
    }

    /// Makes a true print of every sheet at once, for whoever is in a hurry.
    func developAllTapped() {
        guard phase == .blank || phase == .lifted else { return }
        let made = settings.printsMade
        for sheet in sheets {
            finish(sheet.id, with: PrintDevelopment.adjustments(at: PrintDevelopment.ideal))
        }
        announce(since: made)
        next()
    }

    private func finish(_ id: Photo.ID, with adjustments: PhotoAdjustments) {
        photos.develop(id: id, adjustments: adjustments)
        settings.printsMade += 1
        if let print = photos.photo(id: id) {
            saver.save(print)
        }
    }

    private func announce(since made: Int) {
        let earned = CameraStyle.unlocked(byPrints: settings.printsMade).last { $0.printsNeeded > made }
        toasts.show(earned.map { "New film: \($0.name)" } ?? saver.savedText)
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
            phase = .blank
        }
    }

    private func stopTicking() {
        ticker?.cancel()
        ticker = nil
    }
}
