import Foundation

/// Brings pictures in from outside the camera, as exposed sheets for the darkroom.
protocol PhotoImporting: AnyObject {
    /// Files each picture in the library as a sheet on this film. The completion gets the sheets that
    /// could be made, in the order the pictures were given.
    func makeSheets(from pictures: [Data], film: CameraStyle, completion: @escaping @MainActor ([Photo]) -> Void)
}
