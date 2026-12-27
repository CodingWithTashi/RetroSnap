import Testing
@testable import Retrosnap

@MainActor
struct GalleryViewModelTests {

    private func make(_ world: TestWorld) -> GalleryViewModel {
        GalleryViewModel(photos: world.photos, router: world.router, dayLabeler: DayLabeler(clock: world.clock))
    }

    @Test func groupsPhotosByDayNewestFirst() {
        let vm = make(TestWorld(path: [.gallery]))
        #expect(vm.sections.map(\.title) == ["Today", "Yesterday", "October 4"])
        #expect(vm.sections.map(\.countText) == ["4", "5", "4"])
        #expect(vm.sections[0].photos.map(\.id) == ["s1", "s2", "s3", "s4"])
        #expect(vm.sections[2].photos.map(\.id) == ["s10", "s11", "s12", "s13"])
        #expect(!vm.isEmpty)
    }

    @Test func aNewShotLeadsToday() {
        let world = TestWorld(path: [.gallery])
        let vm = make(world)
        world.photos.add(world.camera.capturePhoto(style: .digicam, facing: .back))
        #expect(vm.sections[0].countText == "5")
        #expect(vm.sections[0].photos.first?.camera == .digicam)
    }

    @Test func daysWithNoPhotosLeftDisappear() {
        let world = TestWorld(path: [.gallery])
        let vm = make(world)
        for id in ["s1", "s2", "s3", "s4"] {
            world.photos.delete(id: id)
        }
        #expect(vm.sections.map(\.title) == ["Yesterday", "October 4"])
    }

    @Test func aDayHangsThreePrintsToALine() {
        let vm = make(TestWorld(path: [.gallery]))
        #expect(vm.sections[0].lines.map { $0.photos.map(\.id) } == [["s1", "s2", "s3"], ["s4"]])
        #expect(vm.sections[1].lines.map(\.photos.count) == [3, 2])
        #expect(vm.sections[1].lines.map(\.id) == ["s5", "s8"])
    }

    @Test func aPrintHangsTheSameWayEveryTime() {
        let tilts = (1...13).map { DryingLine.tilt(for: "s\($0)") }
        #expect(tilts == (1...13).map { DryingLine.tilt(for: "s\($0)") })
        #expect(tilts.allSatisfy { abs($0) <= DryingLine.sway })
        // They do not all hang alike.
        #expect(Set(tilts.map { ($0 * 10).rounded() }).count > 4)
    }

    @Test func sheetsStillToDevelopAreSaidOnTheWayToTheDarkroom() {
        let world = TestWorld(path: [.gallery])
        let vm = make(world)
        #expect(vm.waitingText == nil)

        var sheet = world.photo("sheet1")
        sheet.isUndeveloped = true
        world.photos.add(sheet)
        #expect(vm.waitingText == "1 sheet is waiting in the darkroom")
        var other = world.photo("sheet2")
        other.isUndeveloped = true
        world.photos.add(other)
        #expect(vm.waitingText == "2 sheets are waiting in the darkroom")
        #expect(vm.sections[0].countText == "4")

        vm.darkroomTapped()
        #expect(world.router.path == [.gallery, .darkroom(nil)])
    }

    @Test func cameraPillIsQuietWhenThereArePhotos() {
        let vm = make(TestWorld(path: [.gallery]))
        #expect(vm.actionTitle == "Camera")
        #expect(!vm.isActionPrimary)
    }

    @Test func emptyGalleryPromotesTakingAPhoto() {
        let vm = make(TestWorld(photos: [], path: [.gallery]))
        #expect(vm.isEmpty)
        #expect(vm.sections.isEmpty)
        #expect(vm.actionTitle == "Take a photo")
        #expect(vm.isActionPrimary)
    }

    @Test func openingAPhotoPushesTheViewer() {
        let world = TestWorld(path: [.gallery])
        let vm = make(world)
        vm.open(vm.sections[1].photos[2])
        #expect(world.router.path == [.gallery, .viewer("s7")])
    }

    @Test func closeAndCameraPillBothReturnToTheCamera() {
        let world = TestWorld(path: [.gallery])
        make(world).closeTapped()
        #expect(world.router.path.isEmpty)

        let other = TestWorld(path: [.gallery])
        make(other).cameraTapped()
        #expect(other.router.path.isEmpty)
    }

    @Test func settingsOpensFromTheGallery() {
        let world = TestWorld(path: [.gallery])
        make(world).settingsTapped()
        #expect(world.router.path == [.gallery, .settings])
    }

    @Test func tilesDescribeThemselvesForVoiceOver() {
        let world = TestWorld(path: [.gallery])
        let vm = make(world)
        #expect(vm.accessibilityLabel(for: world.photos.photos[0]) == "35mm Film photo, Today")
        let clip = world.camera.finishRecording(seconds: 5, style: .camcorder, facing: .back)
        #expect(vm.accessibilityLabel(for: clip) == "Camcorder video, Today")
        var collage = world.photo("collage")
        collage.isCollage = true
        #expect(vm.accessibilityLabel(for: collage) == "Collage, Today")
    }
}
