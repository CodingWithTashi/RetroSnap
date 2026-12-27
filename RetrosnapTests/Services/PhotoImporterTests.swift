import CoreGraphics
import ImageIO
import Foundation
import Testing
@testable import Retrosnap

@MainActor
final class PhotoImporterTests {
    private let folder = PhotoLibraryFolder(
        url: FileManager.default.temporaryDirectory.appendingPathComponent("PhotoImporterTests-\(UUID().uuidString)")
    )

    deinit {
        try? FileManager.default.removeItem(at: folder.url)
    }

    @Test func aPictureIsCutToThePapersShapeFromItsMiddle() {
        #expect(PhotoImporter.paperCrop(width: 400, height: 300) == CGRect(x: 87, y: 0, width: 225, height: 300))
        #expect(PhotoImporter.paperCrop(width: 300, height: 400) == CGRect(x: 0, y: 0, width: 300, height: 400))
        #expect(PhotoImporter.paperCrop(width: 300, height: 600) == CGRect(x: 0, y: 100, width: 300, height: 400))
    }

    @Test func aSidewaysPictureBecomesAnUprightSheet() async throws {
        let sideways = makeJPEG(width: 400, height: 300, orientation: .right)
        let sheet = try #require(await PhotoImporter.sheet(from: sideways))
        let picture = try #require(describe(sheet.picture))
        #expect(picture.width == 300)
        #expect(picture.height == 400)
        #expect(sheet.takenAt == nil)
    }

    @Test func whatIsNotAPictureMakesNoSheet() async {
        #expect(await PhotoImporter.sheet(from: Data([1, 2, 3])) == nil)
    }

    @Test func sheetsAreFiledInTheLibraryOnTheFilmAsked() async throws {
        let clock = FixedClock.design
        let importer = PhotoImporter(folder: folder, clock: clock)
        let pictures = [makeJPEG(width: 400, height: 300), Data([1, 2, 3])]
        let sheets: [Photo] = await withCheckedContinuation { continuation in
            importer.makeSheets(from: pictures, film: .tintype) { sheets in
                continuation.resume(returning: sheets)
            }
        }
        #expect(sheets.count == 1)
        let sheet = try #require(sheets.first)
        #expect(sheet.camera == .tintype)
        #expect(sheet.isUndeveloped)
        #expect(sheet.isBroughtIn)
        #expect(sheet.capturedAt == clock.now)
        #expect(sheet.fileNames.count == 2)
        for name in sheet.fileNames {
            #expect(FileManager.default.fileExists(atPath: folder.url(for: name).path))
        }
        let filed = try Data(contentsOf: folder.url(for: "\(sheet.id).jpg"))
        let picture = try #require(describe(filed))
        #expect(picture.width == 225)
        #expect(picture.height == 300)
    }
}
