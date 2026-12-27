import Foundation
import Observation

/// The sheet of paper on the welcome screen. It can be developed by holding it, the way every print is
/// developed later, so the first thing the app shows is the thing it is about.
@Observable
final class WelcomeViewModel {
    enum Phase: Hashable, Sendable {
        case blank
        case developing
        case lifted
    }

    private(set) var phase = Phase.blank
    private(set) var level = 0.0

    @ObservationIgnored private let scheduler: any Scheduling
    @ObservationIgnored private let feedback: FeedbackCenter
    @ObservationIgnored private var ticker: (any ScheduledWork)?

    /// - Parameter preset: A state for screenshots, which cannot hold a finger down.
    init(scheduler: any Scheduling, feedback: FeedbackCenter, preset: DarkroomViewModel.Preset = DarkroomViewModel.Preset()) {
        self.scheduler = scheduler
        self.feedback = feedback
        if let posed = preset.level {
            level = posed
            phase = preset.isLifted ? .lifted : .developing
        }
    }

    /// The white light is on.
    var isLit: Bool {
        phase == .lifted
    }

    var emergence: Double {
        isLit ? 1 : PrintDevelopment.emergence(at: level)
    }

    var adjustments: PhotoAdjustments {
        PrintDevelopment.adjustments(at: level)
    }

    var hint: String {
        switch phase {
        case .blank: "Try it. Hold the paper under."
        case .developing: level < PrintDevelopment.trueRange.lowerBound ? "Coming up…" : "Lift it when you like it."
        case .lifted: "\(PrintDevelopment.name(at: level)). Every one is made like this."
        }
    }

    var accessibilityLabel: String {
        switch phase {
        case .blank, .developing: "A blank sheet of photo paper in a tray. Double tap to develop it."
        case .lifted: "Your first print, developed by hand."
        }
    }

    /// A finger has come down on the sheet, or lifted off it.
    func holding(_ isHolding: Bool) {
        isHolding ? lower() : lift()
    }

    private func lower() {
        guard phase != .developing else { return }
        // A finished print goes back to blank paper, to be tried again.
        level = 0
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
