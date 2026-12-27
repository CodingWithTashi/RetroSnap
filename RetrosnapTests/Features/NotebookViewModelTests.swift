import Testing
@testable import Retrosnap

@MainActor
struct NotebookViewModelTests {
    private let world = TestWorld(path: [.darkroom(nil), .notebook])

    private func make() -> NotebookViewModel {
        NotebookViewModel(settings: world.settings, router: world.router)
    }

    @Test func anEmptyNotebookListsEverythingStillToFind() {
        let vm = make()
        #expect(vm.entries.map(\.discovery) == Discovery.allCases)
        #expect(vm.entries.allSatisfy { !$0.isFound })
        #expect(vm.countText == "0 of 16 found")
        #expect(vm.bathText == "3 more notes for the selenium bath.")
        #expect(vm.baths.map(\.tone) == [.sepia, .selenium, .gold, .iron, .copper])
        #expect(vm.baths.map(\.isOnShelf) == [true, false, false, false, false])
        #expect(vm.accessibilityLabel(for: vm.entries[0]) == "First print. Not found yet. Keep a print you developed.")
    }

    @Test func notesPutBathsOnTheShelf() {
        world.settings.discoveries = [.firstPrint, .truePrint, .ghost, .midnight, .lightLeak]
        let vm = make()
        #expect(vm.countText == "5 of 16 found")
        #expect(vm.entries.filter(\.isFound).map(\.discovery) == [.firstPrint, .truePrint, .ghost, .midnight, .lightLeak])
        #expect(vm.bathText == "1 more note for the gold bath.")
        #expect(vm.baths.map(\.isOnShelf) == [true, true, false, false, false])
        #expect(vm.baths[1].caption == "On the shelf")
        #expect(vm.baths[2].caption == "6 notes")
        #expect(vm.accessibilityLabel(for: vm.baths[1]) == "Selenium bath, on the shelf")
        #expect(vm.accessibilityLabel(for: vm.baths[2]) == "Gold bath, at 6 notes")
        #expect(vm.accessibilityLabel(for: vm.entries[0]) == "First print. Found. Keep a print you developed.")
    }

    @Test func twelveNotesEarnEveryBath() {
        world.settings.discoveries = Set(Discovery.allCases.prefix(12))
        let vm = make()
        #expect(vm.bathText == "Every bath is on your shelf.")
        #expect(vm.baths.allSatisfy { $0.isOnShelf })
    }

    @Test func openingTheNotebookMarksItsNotesAsRead() {
        world.settings.discoveries = [.firstPrint]
        let vm = make()
        vm.appeared()
        #expect(world.settings.notesSeen == 1)
        vm.backTapped()
        #expect(world.router.path == [.darkroom(nil)])
    }
}
