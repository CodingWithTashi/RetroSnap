import Testing
@testable import Retrosnap

@MainActor
struct WelcomeViewModelTests {
    private let scheduler = ManualScheduler()
    private let feedback = FeedbackSpy()
    private let viewModel: WelcomeViewModel

    init() {
        let settings = InMemorySettingsStore()
        viewModel = WelcomeViewModel(scheduler: scheduler, feedback: FeedbackCenter(output: feedback, settings: settings))
    }

    @Test func theSheetStartsBlankUnderTheRedLight() {
        #expect(viewModel.phase == .blank)
        #expect(viewModel.emergence == 0)
        #expect(!viewModel.isLit)
        #expect(viewModel.hint == "Try it. Hold the paper under.")
    }

    @Test func holdingItDevelopsItAndLiftingTurnsTheLightOn() {
        viewModel.holding(true)
        scheduler.advance(by: .milliseconds(3500))
        #expect(viewModel.phase == .developing)
        #expect(PrintDevelopment.trueRange.contains(viewModel.level))
        #expect(viewModel.hint == "Lift it when you like it.")

        viewModel.holding(false)
        #expect(viewModel.isLit)
        #expect(viewModel.emergence == 1)
        #expect(viewModel.hint == "True print. Every one is made like this.")

        // The paper is out of the tray, so it develops no further.
        let lifted = viewModel.level
        scheduler.advance(by: .seconds(2))
        #expect(viewModel.level == lifted)
    }

    @Test func liftedTooSoonThePaperIsStillBlank() {
        viewModel.holding(true)
        scheduler.advance(by: .milliseconds(300))
        viewModel.holding(false)
        #expect(viewModel.phase == .blank)
        #expect(viewModel.level == 0)
    }

    @Test func aFinishedPrintCanBeTriedAgain() {
        viewModel.holding(true)
        scheduler.advance(by: .seconds(6))
        viewModel.holding(false)
        #expect(viewModel.level == 1)
        #expect(viewModel.hint == "Deep print. Every one is made like this.")

        viewModel.holding(true)
        #expect(viewModel.phase == .developing)
        #expect(viewModel.level == 0)
    }

    @Test func itCanBeDevelopedWithoutHolding() {
        viewModel.developWithoutHolding()
        #expect(viewModel.isLit)
        #expect(viewModel.level == PrintDevelopment.ideal)
        #expect(viewModel.accessibilityLabel == "Your first print, developed by hand.")
    }

    @Test func leavingTheScreenWhileHoldingPutsTheBlankSheetBack() {
        viewModel.holding(true)
        scheduler.advance(by: .seconds(1))
        viewModel.disappeared()
        #expect(viewModel.phase == .blank)
        scheduler.advance(by: .seconds(1))
        #expect(viewModel.level == 0)
    }

    @Test func aPosedSheetIsShownAsItIs() {
        let settings = InMemorySettingsStore()
        let posed = WelcomeViewModel(
            scheduler: scheduler, feedback: FeedbackCenter(output: feedback, settings: settings),
            preset: DarkroomViewModel.Preset(level: 0.7, isLifted: true)
        )
        #expect(posed.isLit)
        #expect(posed.level == 0.7)
    }
}
