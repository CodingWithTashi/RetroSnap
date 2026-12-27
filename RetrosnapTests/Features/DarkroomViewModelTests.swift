import Foundation
import Testing
@testable import Retrosnap

@MainActor
struct DarkroomViewModelTests {
    private let world: TestWorld

    init() {
        let seed = TestWorld().photos.photos.enumerated().map { index, photo in
            var photo = photo
            photo.isUndeveloped = index < 3
            return photo
        }
        world = TestWorld(photos: seed, path: [.darkroom(nil)])
        world.settings.developsByHand = true
    }

    private func make(photoID: Photo.ID? = nil, leak: Int = 0, clock: (any DateProviding)? = nil) -> DarkroomViewModel {
        DarkroomViewModel(
            photoID: photoID, photos: world.photos, settings: world.settings, saver: world.saver,
            feedback: world.feedback, router: world.router, toasts: world.toasts, scheduler: world.scheduler,
            dayLabeler: DayLabeler(clock: world.clock), reminder: world.reminder, importer: world.importer,
            clock: clock ?? world.clock, drawLeak: { leak }
        )
    }

    private func hold(_ vm: DarkroomViewModel, until level: Double) {
        vm.holding(true)
        while vm.level < level {
            world.scheduler.advance(by: PrintDevelopment.tick)
        }
        vm.holding(false)
    }

    @Test func startsWithTheSheetThatHasWaitedLongest() {
        let vm = make()
        #expect(vm.currentID == "s3")
        #expect(vm.phase == .blank)
        #expect(vm.countText == "3 sheets waiting")
        #expect(make(photoID: "s1").currentID == "s1")
    }

    @Test func holdingBringsThePictureUpAndLiftingStopsIt() {
        let vm = make()
        vm.holding(true)
        #expect(vm.phase == .developing)
        world.scheduler.advance(by: .seconds(2))
        #expect(vm.level > 0.35 && vm.level < 0.45)
        vm.holding(false)
        let lifted = vm.level
        #expect(vm.phase == .lifted)
        world.scheduler.advance(by: .seconds(2))
        #expect(vm.level == lifted)
    }

    @Test func aTouchTooShortToShowAnythingLeavesTheSheetBlank() {
        let vm = make()
        vm.holding(true)
        world.scheduler.advance(by: .milliseconds(200))
        vm.holding(false)
        #expect(vm.phase == .blank)
        #expect(vm.level == 0)
    }

    @Test func thePictureNeverGoesPastBlack() {
        let vm = make()
        vm.holding(true)
        world.scheduler.advance(by: .seconds(9))
        #expect(vm.level == 1)
    }

    @Test func timeInTheTrayDecidesThePrint() {
        #expect(PrintDevelopment.adjustments(at: PrintDevelopment.ideal) == .neutral)
        let early = PrintDevelopment.adjustments(at: 0.3)
        let late = PrintDevelopment.adjustments(at: 1)
        #expect(early.exposure > 0 && early.contrast < 0 && early.grain < 50)
        #expect(late.exposure < 0 && late.contrast > 0 && late.grain > 50)
        #expect(PrintDevelopment.name(at: 0.3) == "Faint print")
        #expect(PrintDevelopment.name(at: 0.7) == "True print")
        #expect(PrintDevelopment.name(at: 1) == "Deep print")
    }

    @Test func keepingFilesThePrintAndSavesItToPhotos() {
        let vm = make()
        hold(vm, until: 0.95)
        let made = vm.adjustments
        vm.keepTapped()
        #expect(world.photos.photo(id: "s3")?.isUndeveloped == false)
        #expect(world.photos.photo(id: "s3")?.adjustments == made)
        #expect(world.exporter.savedIDs == ["s3"])
        #expect(world.settings.printsMade == 1)
        #expect(vm.currentID == "s2")
        #expect(vm.phase == .blank)
    }

    @Test func aLightLeakShowsOnlyOnceLiftedAndCanBeRemoved() {
        let vm = make(leak: 2)
        vm.holding(true)
        world.scheduler.advance(by: .seconds(3))
        #expect(vm.adjustments.leak == 0)
        vm.holding(false)
        #expect(vm.hasLeak)
        #expect(vm.adjustments.leak == 2)
        vm.leakTapped()
        #expect(vm.adjustments.leak == 0)
        vm.keepTapped()
        #expect(world.photos.photo(id: "s3")?.adjustments.leak == 0)
    }

    @Test func startingOverGivesABlankSheet() {
        let vm = make()
        hold(vm, until: 0.5)
        vm.startOverTapped()
        #expect(vm.phase == .blank)
        #expect(vm.level == 0)
        #expect(world.photos.waitingSheets.count == 3)

        hold(vm, until: 0.5)
        vm.keepTapped()
        #expect(world.settings.discoveries.contains(.secondThoughts))
    }

    // MARK: Craft

    @Test func rubbingThePaperDarkensItThere() {
        let vm = make()
        vm.holding(true)
        world.scheduler.advance(by: .seconds(1))
        // A finger that only holds the paper still shifts a little, and that is not rubbing.
        vm.rubbed(x: 0.2, y: 0.2)
        vm.rubbed(x: 0.22, y: 0.2)
        #expect(vm.burns.isEmpty)

        for _ in 0..<4 {
            vm.rubbed(x: 0.6, y: 0.2)
            vm.rubbed(x: 0.2, y: 0.2)
        }
        // The stroke is laid down as a few places side by side, not one in its middle.
        #expect(vm.burns.count >= 3)
        #expect(vm.burns.allSatisfy { abs($0.y - 0.2) < 0.001 && $0.x > 0.15 && $0.x < 0.65 })
        #expect(vm.adjustments.burns.total > 1)

        world.scheduler.advance(by: .seconds(2))
        vm.holding(false)
        vm.keepTapped()
        #expect((world.photos.photo(id: "s3")?.adjustments.burns.total ?? 0) > 1)
        #expect(world.settings.discoveries.contains(.burnedIn))
    }

    @Test func aPrintHoldsOnlySoManyRubbedPlaces() {
        var burns: [Burn] = []
        for step in 0..<200 {
            burns.rub(x: Double(step % 20) / 20, y: Double(step / 20) / 10, by: 0.4)
        }
        #expect(burns.count == Burn.limit)
        #expect(burns.allSatisfy { $0.amount <= 1 })
    }

    @Test func aPrintPutBackUnderAfterSeeingTheLightTurnsOver() {
        let vm = make()
        hold(vm, until: 0.45)
        #expect(vm.phase == .lifted)
        #expect(vm.adjustments.solarise == 0)

        vm.holding(true)
        #expect(vm.phase == .developing)
        #expect(vm.title == "Turning over…")
        world.scheduler.advance(by: .seconds(1))
        vm.holding(false)
        #expect(vm.phase == .lifted)
        #expect(vm.adjustments.solarise == 100)
        #expect(vm.title == "Solarised print")

        vm.keepTapped()
        #expect(world.photos.photo(id: "s3")?.adjustments.solarise == 100)
        #expect(world.settings.discoveries.contains(.turnedOver))
    }

    @Test func aTouchOnALiftedPrintChangesNothing() {
        let vm = make()
        hold(vm, until: 0.5)
        let lifted = vm.level
        vm.holding(true)
        world.scheduler.advance(by: .milliseconds(150))
        vm.holding(false)
        #expect(vm.phase == .lifted)
        #expect(!vm.isSolarised)
        #expect(vm.adjustments.solarise == 0)
        #expect(vm.level == lifted)
    }

    @Test func aFinishedPrintCanBeDippedInABathThatIsOnTheShelf() {
        let vm = make()
        hold(vm, until: 0.7)
        #expect(vm.bathLabel(.sepia) == "Sepia bath")
        #expect(vm.bathLabel(.gold) == "Gold bath, locked. 6 more notes")
        vm.bathTapped(.sepia)
        #expect(vm.tone == .sepia)
        #expect(vm.adjustments.tone == .sepia)

        vm.bathTapped(.gold)
        #expect(vm.tone == .sepia)
        #expect(world.toasts.current?.text == "6 more notes for the gold bath")

        world.settings.discoveries = Set(Discovery.allCases.prefix(6))
        vm.bathTapped(.gold)
        #expect(vm.tone == .gold)
        vm.keepTapped()
        #expect(world.photos.photo(id: "s3")?.adjustments.tone == .gold)
        #expect(world.settings.discoveries.contains(.firstBath))
    }

    // MARK: The notebook

    @Test func whatAPrintIsTheFirstOfGoesInTheNotebook() {
        let vm = make()
        #expect(!vm.hasNewNotes)
        hold(vm, until: PrintDevelopment.ideal)
        vm.keepTapped()
        #expect(world.settings.discoveries == [.firstPrint, .truePrint])
        #expect(world.toasts.current?.text == "2 new notes")
        #expect(vm.hasNewNotes)
        #expect(vm.notebookLabel == "Notebook, new notes")

        world.toasts.performAction()
        #expect(world.router.path == [.darkroom(nil), .notebook])
        world.router.back()

        // The same kind of print again adds nothing, and says where it went as before.
        hold(vm, until: PrintDevelopment.ideal)
        vm.keepTapped()
        #expect(world.settings.discoveries.count == 2)
        #expect(world.toasts.current?.text == "Saved to Photos")
    }

    @Test func theThirdNotePutsABathOnTheShelf() {
        world.settings.discoveries = [.firstPrint, .truePrint]
        let vm = make()
        hold(vm, until: 0.3)
        vm.keepTapped()
        #expect(world.settings.discoveries.contains(.ghost))
        #expect(world.toasts.current?.text == "New bath: Selenium")
        #expect(vm.isOnShelf(.selenium))
    }

    @Test func developingLateAtNightIsTheNightShift() throws {
        let calendar = world.clock.calendar
        let late = try #require(calendar.date(bySettingHour: 23, minute: 5, second: 0, of: world.clock.now))
        let vm = make(clock: FixedClock(now: late, calendar: calendar))
        hold(vm, until: 0.5)
        vm.keepTapped()
        #expect(world.settings.discoveries.contains(.nightShift))
    }

    @Test func discoveriesFollowWhatWasDoneToThePrint() {
        #expect(Discovery.made(by: PrintFacts(level: 0.7)) == [.firstPrint, .truePrint])
        #expect(Discovery.made(by: PrintFacts(level: nil, hour: 23)) == [.firstPrint])
        #expect(Discovery.made(by: PrintFacts(level: 0.2)) == [.firstPrint, .ghost])
        #expect(Discovery.made(by: PrintFacts(level: 0.97, hour: 2)) == [.firstPrint, .midnight, .nightShift])

        var crafted = PhotoAdjustments.neutral
        crafted.leak = 2
        crafted.burns = [Burn(x: 0.5, y: 0.5, amount: 0.8)]
        crafted.solarise = 60
        crafted.tone = .copper
        let everything = Discovery.made(by: PrintFacts(
            level: 0.5, adjustments: crafted, startedOver: true, isBroughtIn: true, printsMade: 36,
            films: Set(CameraStyle.allCases.prefix(6)), tones: Set(PrintTone.baths)
        ))
        #expect(everything == [
            .firstPrint, .lightLeak, .secondThoughts, .burnedIn, .turnedOver, .firstBath, .kitchenSink, .broughtIn,
            .sixFilms, .fullRoll, .everyBath,
        ])
        #expect(Discovery.allCases.count == 16)
        #expect(PrintTone.unlocked(byNotes: 6) == [.none, .sepia, .selenium, .gold])
        #expect(PrintTone.next(afterNotes: 6) == .iron)
        #expect(PrintTone.next(afterNotes: 12) == nil)
    }

    // MARK: Photos from the library

    @Test func photosBroughtInWaitAsSheetsOnTheFilmInTheCamera() {
        world.settings.lastCamera = .nocturne
        let vm = make()
        vm.bringInTapped()
        #expect(vm.isChoosingPhotos)
        #expect(vm.bringInTitle == "Bring in photos")
        // Photos kept in iCloud take a moment to arrive, and the button says so meanwhile.
        vm.fetchingChosenPhotos()
        #expect(vm.bringInTitle == "Bringing them in…")
        vm.chose([Data([1]), Data([2])], of: 2)
        #expect(vm.bringInTitle == "Bring in photos")
        let sheets = world.photos.waitingSheets
        #expect(sheets.count == 5)
        #expect(sheets.last?.camera == .nocturne)
        #expect(sheets.last?.isBroughtIn == true)
        #expect(world.toasts.current?.text == "2 sheets added")
        #expect(vm.currentID == "s3")

        vm.pick(sheets[4].id)
        hold(vm, until: 0.5)
        vm.keepTapped()
        #expect(world.settings.discoveries.contains(.broughtIn))
        // Nocturne is the sixth film among the prints.
        #expect(world.settings.discoveries.contains(.sixFilms))
    }

    @Test func aPhotoThatCannotBeReadIsNotBroughtIn() {
        let vm = make()
        vm.chose([], of: 1)
        #expect(world.toasts.current?.text == "Couldn’t bring that photo in")
        #expect(world.photos.waitingSheets.count == 3)
    }

    @Test func aPhotoBroughtInToAnEmptyDarkroomGoesStraightInTheTray() {
        let vm = make()
        vm.developAllTapped()
        #expect(vm.phase == .done)
        vm.chose([Data([1])], of: 1)
        #expect(vm.phase == .blank)
        #expect(vm.currentID == world.photos.waitingSheets.first?.id)
        #expect(vm.countText == "1 sheet waiting")
    }

    @Test func developingAllMakesTruePrintsOfEverySheet() {
        let vm = make()
        vm.developAllTapped()
        #expect(world.photos.waitingSheets.isEmpty)
        #expect(world.exporter.savedIDs == ["s3", "s2", "s1"])
        #expect(vm.phase == .done)
        #expect(vm.nextFilm == .blueprint)
        #expect(world.toasts.current?.text == "New film: Tintype")
        #expect(vm.message == "3 prints made. 5 more for Blueprint film.")
    }

    @Test func aSheetThrownAwayCanComeBack() {
        let vm = make()
        vm.discardTapped()
        #expect(world.photos.photo(id: "s3") == nil)
        #expect(vm.currentID == "s2")
        world.toasts.performAction()
        #expect(world.photos.photo(id: "s3")?.isUndeveloped == true)
    }

    @Test func leavingOffersTheReminderOnce() {
        let vm = make()
        vm.closeTapped()
        #expect(world.router.path.isEmpty)
        #expect(world.toasts.current?.actionTitle == "Remind me")
        world.toasts.performAction()
        #expect(world.settings.darkroomReminder)
        #expect(world.settings.hasOfferedReminder)
    }

    @Test func theReminderIsForTheNextEveningAndOnlyWhileSheetsWait() {
        world.reminder.appLeft()
        #expect(world.notifications.scheduled == nil)

        world.reminder.turnOn()
        world.reminder.appLeft()
        let expected = world.clock.calendar.date(from: DateComponents(year: 2026, month: 10, day: 12, hour: 19))
        #expect(world.notifications.scheduled?.date == expected)
        #expect(world.notifications.scheduled?.message == "3 photos are waiting to be developed.")

        world.reminder.appOpened()
        #expect(world.notifications.scheduled == nil)

        make().developAllTapped()
        world.reminder.appLeft()
        #expect(world.notifications.scheduled == nil)
    }

    // MARK: Elsewhere in the app

    private func camera() -> CameraViewModel {
        world.settings.hasSeenCameraIntro = true
        return CameraViewModel(
            config: AppConfig(), photos: world.photos, camera: world.camera, permissions: world.permissions,
            storage: world.storage, settings: world.settings, feedback: world.feedback, saver: world.saver,
            location: world.location, router: world.router, toasts: world.toasts, scheduler: world.scheduler
        )
    }

    @Test func waitingSheetsStayOutOfTheGallery() {
        let gallery = GalleryViewModel(photos: world.photos, router: world.router, dayLabeler: DayLabeler(clock: world.clock))
        let shown = gallery.sections.flatMap(\.photos).map(\.id)
        #expect(shown.count == 10)
        #expect(!shown.contains("s1"))
    }

    @Test func aNewPhotoWaitsInTheDarkroomAndTheFirstOneOpensIt() {
        world.router.returnToCamera()
        let vm = camera()
        vm.shutterTapped()
        world.scheduler.advance(by: .seconds(1))
        let id = world.photos.photos[0].id
        #expect(world.photos.photos[0].isUndeveloped)
        #expect(world.exporter.savedIDs.isEmpty)
        #expect(world.router.path == [.darkroom(id)])

        world.router.returnToCamera()
        vm.shutterTapped()
        world.scheduler.advance(by: .seconds(1))
        #expect(world.router.path.isEmpty)
        #expect(world.toasts.current?.text == "In the darkroom · 35mm Film")
        #expect(vm.waitingCount == 5)
    }

    @Test func someoneFromBeforeTheDarkroomIsShownItOnce() {
        make().developAllTapped()
        world.settings.printsMade = 0
        world.settings.hasTakenFirstPhoto = true
        world.router.returnToCamera()
        let vm = camera()
        vm.shutterTapped()
        world.scheduler.advance(by: .seconds(1))
        #expect(world.router.path == [.darkroom(world.photos.photos[0].id)])

        world.router.returnToCamera()
        vm.shutterTapped()
        world.scheduler.advance(by: .seconds(1))
        #expect(world.router.path.isEmpty)
    }

    @Test func aFilmCannotBeUsedBeforeItIsEarned() {
        let vm = camera()
        vm.pick(.tintype)
        #expect(vm.style == .film)
        #expect(world.toasts.current?.text == "3 more prints for Tintype")
        world.settings.printsMade = 3
        vm.pick(.tintype)
        #expect(vm.style == .tintype)
    }

    @Test func librariesSavedBeforeTheDarkroomStillOpen() throws {
        let old = #"{"id":"a","image":{"live":{}},"camera":"vhs","capturedAt":813400000,"adjustments":{"intensity":100,"grain":50,"exposure":0,"contrast":0,"warmth":0}}"#
        let photo = try JSONDecoder().decode(Photo.self, from: Data(old.utf8))
        #expect(!photo.isUndeveloped)
        #expect(!photo.isBroughtIn)
        #expect(photo.adjustments == .neutral)
    }

    @Test func aPrintsCraftSurvivesBeingSaved() throws {
        var print = world.photo("p")
        print.isBroughtIn = true
        print.adjustments.burns = [Burn(x: 0.25, y: 0.75, amount: 0.5)]
        print.adjustments.solarise = 70
        print.adjustments.tone = .iron
        let saved = try JSONDecoder().decode(Photo.self, from: JSONEncoder().encode(print))
        #expect(saved == print)
        #expect(saved.adjustments.hasCraft)
        let tone = try JSONEncoder().encode(print.adjustments.tone)
        #expect(String(decoding: tone, as: UTF8.self) == "\"iron\"")
    }
}
