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

    private func make(photoID: Photo.ID? = nil, leak: Int = 0) -> DarkroomViewModel {
        DarkroomViewModel(
            photoID: photoID, photos: world.photos, settings: world.settings, saver: world.saver,
            feedback: world.feedback, router: world.router, toasts: world.toasts, scheduler: world.scheduler,
            dayLabeler: DayLabeler(clock: world.clock), reminder: world.reminder, drawLeak: { leak }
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
        #expect(photo.adjustments == .neutral)
    }
}
