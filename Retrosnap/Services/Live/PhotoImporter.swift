import CoreGraphics
import Foundation
import ImageIO
import os

/// Files pictures chosen from the Photos library as sheets: upright, cut to the paper's 3:4 from the middle,
/// and no larger than the camera's own shots.
final class PhotoImporter: PhotoImporting {
    private static let log = Logger.retroSnap("import")
    /// The longest side of a sheet, in pixels.
    nonisolated static let maxPixelSize = 4032
    private nonisolated static let quality = 0.92

    private let folder: PhotoLibraryFolder
    private let clock: any DateProviding

    init(folder: PhotoLibraryFolder, clock: any DateProviding) {
        self.folder = folder
        self.clock = clock
    }

    func makeSheets(from pictures: [Data], film: CameraStyle, completion: @escaping @MainActor ([Photo]) -> Void) {
        let folder = folder
        let now = clock.now
        Task {
            var sheets: [Photo] = []
            for picture in pictures {
                guard let sheet = await Self.sheet(from: picture) else {
                    Self.log.error("A chosen picture could not be read")
                    continue
                }
                let id = UUID().uuidString
                do {
                    let image = try await folder.storeConcurrently(original: sheet.picture, id: id, fileExtension: "jpg")
                    sheets.append(Photo(
                        id: id, image: image, camera: film, capturedAt: sheet.takenAt ?? now,
                        isUndeveloped: true, isBroughtIn: true
                    ))
                } catch {
                    Self.log.error("A chosen picture could not be filed: \(error.localizedDescription)")
                }
            }
            completion(sheets)
        }
    }

    /// The largest part of a picture with the paper's 3:4 shape, taken from its middle, on whole pixels.
    nonisolated static func paperCrop(width: Int, height: Int) -> CGRect {
        let wide = Double(width)
        let tall = Double(height)
        let size = wide / tall <= 0.75
            ? CGSize(width: wide, height: (wide / 0.75).rounded(.down))
            : CGSize(width: (tall * 0.75).rounded(.down), height: tall)
        return CGRect(
            x: ((wide - size.width) / 2).rounded(.down), y: ((tall - size.height) / 2).rounded(.down),
            width: size.width, height: size.height
        )
    }

    /// One chosen picture as a sheet's JPEG, with the day it was taken when the picture says.
    /// Decoding and encoding a photo take a moment, so not on the main actor.
    @concurrent
    nonisolated static func sheet(from data: Data) async -> (picture: Data, takenAt: Date?)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let upright = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let cut = upright.cropping(to: paperCrop(width: upright.width, height: upright.height)),
              let picture = try? PhotoLibraryFolder.jpeg(cut, quality: quality)
        else { return nil }
        return (picture, takenAt(source))
    }

    private nonisolated static func takenAt(_ source: CGImageSource) -> Date? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String
        else { return nil }
        return PhotoMetadata.formatter("yyyy:MM:dd HH:mm:ss").date(from: text)
    }
}
