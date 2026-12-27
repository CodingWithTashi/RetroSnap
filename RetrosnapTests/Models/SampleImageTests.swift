import Testing
import UIKit
@testable import Retrosnap

/// The pictures that come with the app: each one the code names has to be in the asset catalog.
@MainActor
struct SampleImageTests {
    @Test(arguments: SamplePicture.allCases)
    func everySamplePictureIsInTheAppFullSizeAndSmall(picture: SamplePicture) throws {
        let sample = SampleImage.photo(picture)
        let full = try #require(UIImage(named: sample.full))
        let thumbnail = try #require(UIImage(named: sample.thumbnail))
        #expect(full.size.width * 4 == full.size.height * 3)
        #expect(thumbnail.size.width * 4 == thumbnail.size.height * 3)
        #expect(thumbnail.size.width < full.size.width)
    }

    @Test func everyFilmShowsAPictureOfItsOwn() {
        let samples = CameraStyle.allCases.map { $0.sample }
        #expect(Set(samples).count == CameraStyle.allCases.count)
    }

    @Test(arguments: [SamplePicture.lake, .cake, .flowers, .funfair, .horse])
    func theHowItWorksTilesAreSquare(picture: SamplePicture) throws {
        let tile = try #require(UIImage(named: SampleImage.tile(picture).full))
        #expect(tile.size.width == tile.size.height)
    }

    @Test func theWelcomeSheetAndTheMockCamerasScenesAreInTheApp() {
        #expect(UIImage(named: SampleImage.welcomeHero.full) != nil)
        for scene in [PhotoImage.sceneBack, .sceneFront] {
            guard case .sample(let sample) = scene else {
                Issue.record("The mock camera's scenes are bundled pictures")
                continue
            }
            #expect(UIImage(named: sample.full) != nil)
            #expect(UIImage(named: sample.thumbnail) != nil)
        }
    }
}
