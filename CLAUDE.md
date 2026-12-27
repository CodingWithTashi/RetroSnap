# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

RetroSnap is a vintage-camera app for iPhone, written in SwiftUI with no third-party dependencies (bundle id `com.retrosnap.vintagecamera`, portrait only, app target iOS 17.0).

Its own idea is the darkroom: a photo is not finished when it is taken. It waits as a blank sheet, and the user develops it by holding it in a tray under a red light; when they lift it decides how it looks. While it is in the tray it can be worked on the way a print is: rubbed darker in places, put back under after the light has come on so that its tones turn over, and dipped in a toning bath. A notebook records what the user has found out, and its notes earn the baths. App Review rejected the first version under guideline 4.3 (indistinguishable from existing retro cameras), so new work should build on the darkroom rather than on what other camera apps have.

The app started as a port of the HTML/CSS prototype in `docs/retrosnap-mobile-app-design/project/`, and the code refers to that prototype constantly: a "board" is one of its static screens, and many raw values and constants are its ids and CSS numbers.

- `RetroSnap.dc.html`: the primary design, with every board and the design system.
- `RetroSnapApp.dc.html`: the interactive prototype and its app logic.
- `Photo.dc.html`: the Photo component, with the `LOOKS` table and `renderVals()`.

The screens behind a photo (viewer, edit, print, collage, settings) still follow its layout. The camera body, the darkroom, the colours, the serif lettering and the icon do not come from it and replace it where they differ. Read the HTML and CSS source for dimensions, colours and layout rules; do not render the design files in a browser or screenshot them unless asked.

Current state: on a device everything is real: the camera (photo and video, zoom, flash), permissions, location, the photo library on disk, saving to Photos, the share sheet and AirPrint. The simulator has no camera, so `MockCameraService` stands in for it there and serves one still scene per lens. The Privacy and Help rows of Settings open the addresses in `AppLinks.released` (`App/AppConfig.swift`) and are hidden while those are nil.

## Commands

There is one scheme, `Retrosnap`. Every command takes the same project, scheme and destination:

```bash
# Build
xcodebuild build -project Retrosnap.xcodeproj -scheme Retrosnap \
  -destination 'platform=iOS Simulator,name=Retrosnap 16e'

# All unit tests
xcodebuild test -project Retrosnap.xcodeproj -scheme Retrosnap \
  -destination 'platform=iOS Simulator,name=Retrosnap 16e' \
  -only-testing:RetrosnapTests

# One suite, or one test (Swift Testing: the test name keeps its parentheses)
  -only-testing:RetrosnapTests/GalleryViewModelTests
  -only-testing:'RetrosnapTests/GalleryViewModelTests/aNewShotLeadsToday()'

# One UI test (XCTest: no parentheses)
  -only-testing:RetrosnapUITests/RetrosnapUITests/testVideoRecordsThenShowsTheClip
```

- `xcodebuild test` without `-only-testing` also runs the UI tests, which take about 20 seconds each.
- If a run fails with "Failed to clone device", add `-parallel-testing-enabled NO`. The tests then run on the simulator itself instead of a clone.
- Tests need an iOS 26.2+ simulator, because the test targets' deployment target is 26.2 while the app's is 17.0. The simulators on this machine are `Retrosnap 16e` (iOS 26.3) and `Retrosnap 16 iOS18` (build and run only; its destination needs `,OS=18.0`). List them with `xcrun simctl list devices available`.
- The UI test `testOnboardingShowsOnceAndTheCameraLibraryAndSettingsAreRemembered` launches with `-rsLive fresh`, which wipes the app's saved settings and photos on the simulator it runs on.
- `.github/workflows/ci.yml` runs the unit and UI tests on every pull request and photographs the main screens (`.github/scripts/screenshots.sh`).
- No linter or formatter is configured.
- The project uses file-system-synchronized groups: a file created under `Retrosnap/`, `RetrosnapTests/` or `RetrosnapUITests/` is in its target already. Do not edit `project.pbxproj` to add files.
- `Retrosnap/Info.plist` holds only `UIAppFonts`. Everything else in the Info.plist (usage descriptions, orientations, display name) comes from the `INFOPLIST_KEY_*` build settings in `project.pbxproj`.

### Opening the app in a designed state

Debug builds read `-rs…` launch arguments (`App/LaunchScenario.swift`) that open any screen in any state the design shows, including ones mock data never reaches by itself. Use them to check a screen against its board:

```bash
xcrun simctl install booted "<BUILT_PRODUCTS_DIR>/Retrosnap.app"
xcrun simctl launch --terminate-running-process booted com.retrosnap.vintagecamera \
  -rsScreen gallery -rsVariant empty
xcrun simctl io booted screenshot out.png
```

| Argument | Values |
| --- | --- |
| `-rsScreen` | `welcome` `how` `permCam` `permLib` `camera` `carousel` `darkroom` `notebook` `result` `gallery` `viewer` `edit` `collage` `print` `settings`, plus `catalog` (the design system on one page) and `look` (one camera look full screen) |
| `-rsVariant` | `capture` `saved` `processing` `recording` `videoMode` `video` `denied` `unavailable` `libDenied` `lowStorage` `empty` |
| `-rsCamera` | `film` `disp` `inst` `digi` `vhs` `noct` `tint` `blue` `bus` `attic` `ember` |
| `-rsDevelop` | `0`…`1`: the darkroom with its sheet that far along; `-rsLifted 1` turns the light on, `-rsLeak 1`…`3` adds a light leak. The welcome screen's sheet takes the same two |
| `-rsTone` | `sepia` `selenium` `gold` `iron` `copper`: the lifted print in that bath. `-rsSolarise 0`…`1` turns its tones over, `-rsBurn 1` rubs its top corners |
| `-rsNotes` | how many of the notebook's 16 entries are found, which decides the baths there are to use |
| `-rsPrints` | how many prints have been made, which decides the films there are to use |
| `-rsByHand 0` | photos are finished as they are taken |
| `-rsScenario returning` | skips onboarding and opens on the camera |
| `-rsLive` | `1` runs the live services on what earlier launches saved; `fresh` wipes that first |

On the darkroom screen, `-rsPhoto s6 -rsCamera noct` puts that seed photo in the tray on that film. `LaunchScenario.swift` has the rest (`-rsSheet`, `-rsFirstRun`, `-rsTool`, `-rsEdit`, `-rsCollageStep`, `-rsPhoto`, `-rsSelector`, `-rsAfterCapture`). UI tests pass the same arguments through `app.launchArguments`.

## Architecture

### Composition root, and live versus mock

`RetrosnapApp` picks one of three launches: the unit-test host (an empty window and no services, when `XCTestConfigurationFilePath` is set), the debug design catalog, or the app with an `AppDependencies`.

`AppDependencies` is the only place services are constructed. It owns every service, the `AppRouter`, the `ToastCenter` and the two long-lived view models (onboarding and camera), and has a `make…ViewModel` factory for each pushed screen.

`LaunchScenario.runsLive(onSimulator:)` decides which services run:

- A device launched with no `-rs` arguments runs the live ones (`Services/Live`): `LiveCameraService`, `DiskPhotoStore`, `UserDefaultsSettingsStore`, `LivePermissionService`, `LiveLocationService`, `LiveStorageMonitor`, `PhotoExporter`, `PhotoImporter`, `PhotoShareSheet`, `AirPrinter`, `ClipPlayer` and `PhotoImageLoader`.
- The simulator, and any launch with a `-rs` argument, runs in-memory mocks on `FixedClock.design` (11 October 2026, 4:12 PM) with the 13 `SeedData` photos, unless `-rsLive` is passed.

So running in the simulator from Xcode shows seeded mock data and saves nothing.

The mocks, `SeedData`, `LaunchScenario`, the design catalog and `MockSamples.xcassets` are debug-only: a Release build compiles them out and always runs live.

### Navigation

`AppRouter` is the single source of navigation state: `root` (an onboarding step, or the camera) and `path: [Route]`, bound to the one `NavigationStack` in `RootView`. The camera is the permanent root and every other screen is a `Route` stacked on it.

- View models call router methods (`push`, `back`, `returnToCamera`, `returnToGallery`, `showResult`); views never navigate themselves.
- Steps inside a screen (the three collage steps, viewer paging) are view-model state, not routes.
- The navigation bar is hidden and swipe-back is disabled (`PopGestureDisabler`); each screen draws its own header.
- `ToastCenter` is drawn above the stack, so a toast such as "Photo deleted · Undo" survives the screen change that caused it.

### View models and services

- Each screen in `Features/` is a `View` plus an `@Observable final class` view model. The view takes its view model in `init` and keeps it in `@State`.
- View models hold the logic and the copy, including VoiceOver labels; views are layout.
- Dependencies are protocol existentials (`any PhotoStoring`) passed explicitly through `init` and stored as `@ObservationIgnored private let`. There are no singletons, default arguments or environment objects for services.
- Delayed and repeating work goes through `Scheduling` (`after`, `every`), and "now" comes from `DateProviding`, so tests can run on virtual time. Do not use `Task.sleep`, `Timer` or `Date()` in a view model.

### The camera

- `CameraServicing` is what the camera screen talks to. `LiveCameraService` is its face on the main actor; the `AVCaptureSession` itself lives in the `CaptureSession` actor, on its own queue.
- The viewfinder is not a preview layer. Each camera frame becomes a `CGImage` in a `FrameFeed`, and `PhotoPicture` draws a `.live` image from the feed in the `liveFrames` environment value, so the look's shaders apply to it like to any photo.
- Photos are taken at the phone's best quality (`maxPhotoQualityPrioritization = .quality`), with zero shutter lag and responsive capture on, so the look is drawn over a clean picture.
- Zoom is in the numbers a camera shows (`CameraZoom`: 1 is the main lens, 0.5 the ultra-wide). The back camera is the phone's multi-lens device, and `LensZoom` maps its own zoom numbers onto those.
- The shutter's flash and fly-to-gallery start at the tap, from the viewfinder frame frozen in `LiveCameraService.shotFeed`. The photo lands later (over a second with flash), and until then `CameraViewModel.pendingShot` makes the gallery button show that frozen frame.
- Nothing audio or file related may run on the main actor at the shutter: on a phone the click's `AVAudioPlayer` cost 70 ms to build and 90 ms to start, and opening a HEIC cost 30 ms. `ClickSound` has its own queue, and files are opened in `@concurrent` functions.

### The darkroom

- With "Develop by hand" on, `CameraViewModel.captured` files a photo with `isUndeveloped` set and does not save it to Photos. `PhotoStoring.waitingSheets` is the darkroom's queue; everything else reads `PhotoStoring.prints`. Clips are never sent there.
- `DarkroomViewModel` runs one sheet at a time: blank, developing, lifted. `PrintDevelopment` turns the time in the tray into ordinary `PhotoAdjustments`, so the viewer, the editor and the exporter need to know nothing about it.
- A light leak is `PhotoAdjustments.leak`, drawn by `rs_lightLeak` in `RetroLook.metal`.
- The craft is three more fields of `PhotoAdjustments`, so it also travels with the print everywhere:
  - `burns`: places rubbed darker while the sheet is under (`DarkroomViewModel.rubbed`, `[Burn].rub`). They are drawn over the photo by `BurnLayer` on screen and by `LookRenderer.burned` in files.
  - `solarise`: a lifted print put back under has seen the light, and its tones turn over as it develops on (`PrintDevelopment.solarisation`, `rs_solarise`).
  - `tone`: the bath a lifted print was dipped in (`PrintTone`, `rs_tone`).
  The editor's Reset keeps all three (`PhotoAdjustments.keepingCraft`), because they were made in the tray and cannot be made again.
- `Discovery` is the notebook: 16 things a print can be the first to show. `Discovery.made(by:)` is the only place that decides them, from a `PrintFacts`. They are kept in `settings.discoveries`, and their count unlocks the baths (`PrintTone.notesNeeded`).
- "Bring in photos" turns pictures from the system picker into blank sheets (`PhotoImporting`, `Photo.isBroughtIn`). The picker runs out of process, so it needs no photo library permission.
- The viewer can share a six-second film of a print developing. `DevelopingReel` draws its frames with Core Image from the same `LookRenderer` output as the saved photo, and `PhotoExporter.exportReel` writes them with `AVAssetWriter`.
- `settings.printsMade` counts prints and unlocks films (`CameraStyle.printsNeeded`). Nothing is timed or sold, and "Develop all for me" is always there.
- `DarkroomReminder` sets at most one local notification, for the evening after the app was left, and only once the user has turned it on.

### Photos and persistence

- `Photo.image` is a `PhotoImage`: `.sample` (an asset-catalog picture) or `.file(full:thumbnail:)` (file names inside the library folder).
- The sample pictures are the app's own, made for it, one for every film (`SamplePicture`, `CameraStyle.sample`). They are in `Assets.xcassets/Samples` as `photo-<name>`, `photo-<name>-thumb` and `tile-<name>`; the three only mock data uses and the simulator's two camera scenes are in `MockSamples.xcassets`. None of them come from the prototype or from a stock site.
- `PhotoPicture` is the only view that turns a `PhotoImage` into pixels. File images load through the `photoImageLoader` environment value, which is nil while the app runs on mocks.
- The gallery hangs the prints on drying lines, three to a line (`DryingLine`); a print's tilt comes from its id.
- `MockPhotoStore` and `DiskPhotoStore` both delegate ordering to the `PhotoList` value type: newest first, and Undo puts a photo back next to its older neighbour.
- `DiskPhotoStore` keeps a versioned `library.json` index beside the photo files in `Application Support/Library`. A deleted photo's files stay on disk for the undo window (the toast duration plus one second), and files no photo owns are removed at the next launch.
- `Photo` is `Codable` and written to that index, and `CameraStyle` and `FlashMode` raw values are written to the user defaults. Those raw values are on disk, so do not rename them.

### The look pipeline

A film's look started as a port of the prototype's Photo component (its `LOOKS` table and `renderVals()`) and has since been rebuilt on how film answers light. It is drawn in three steps, and every film is a `CameraLook` recipe for them:

1. The light the film takes in. The picture is softened by the lens (`blurRadius`), and a second copy with only its brightest places left (`rs_glowSource`) is blurred and screened over it: red for halation, near white for bloom (`LookGlow`).
2. How the film answers it. A short colour balance (`LookFilter`, the CSS filter functions plus `.blackAndWhite(sees:)`, which mixes the channels by what the emulsion can see), then the film's own S curve for each colour between its black and its white (`FilmResponse`, `rs_response`). Nothing prints pure black or pure white unless the recipe says so.
3. What happens to the print (`rs_overlays`): tint, flash, colour bleed, solarising, scanlines, a vignette that darkens what is there, the toning bath, light leaks, warmth, and grain. The grain (`rs_grain`) has clumps of three sizes, shows most in the mid-tones, has colour on colour film, and is new on every frame of a clip.

The code for that:

1. `CameraStyle.look` returns the `CameraLook` recipe.
2. `LookRenderModel` combines the recipe with the `PhotoAdjustments` sliders. It is pure and unit-tested. The curve and the glow are not scaled by the effect strength: the whole developed picture is faded in over the plain one (`lookOpacity`).
3. `PhotoLookView` draws the layers: image, developed image, overlays, stamps, then Light and Contrast over everything.
4. `LookShaders` is the only caller of `ShaderLibrary`; `RetroLook.metal` implements the maths on gamma-encoded sRGB. `LookUniforms` works out the numbers both callers pass.

A change to a shader's signature in `RetroLook.metal` needs the matching change in `LookShaders` and in `LookRenderer`, which runs the same shaders as Core Image kernels for the files that leave the app. The renderer tests assert exact pixels, so a change to a recipe or to the maths changes their expected values.

### Design system

`DesignSystem/` ports the prototype's CSS rather than using system styling:

- `DesignLayout` (the `designLayout` environment value) maps offsets measured on the design's 390×844 frame onto the real screen. Screens draw edge to edge with `.ignoresSafeArea()` and position content with `layout.top(y)` and `layout.bottom(y)`.
- Tokens: `RSColor`, `RSTextStyle` applied with `.rsText(…)`, `RSSpacing`, `RSRadius`, `RSMotion`.
- Icons are `RSIcon`, the design's own SVG paths, not SF Symbols. The VT323 font is only for photo stamps.
- `CSSLinearGradient`, `BalancedWrap` and `GlassContainer` / `.glass()` reproduce CSS `linear-gradient`, `text-wrap: pretty` and `backdrop-filter`.

### Concurrency

The app target builds in Swift 5 mode with `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and approachable concurrency, so every declaration is main-actor isolated unless it says otherwise:

- Models and other value types are declared `nonisolated`.
- Work that must leave the main actor is a `@concurrent nonisolated` function (see `PhotoImageLoader.decode`).
- The test targets do not have the default isolation, so test suites are annotated `@MainActor`.

### Tests

- Unit tests use Swift Testing: `@MainActor struct …Tests`, `@Test`, `#expect`.
- `RetrosnapTests/Support` has `TestWorld` (a fully mocked app for view-model tests), `ManualScheduler` (virtual time, moved with `advance(by:)`) and `FeedbackSpy`.
- The test targets check member imports: a test file has to import the module of every member it uses (`ImageIO` for `CGImagePropertyOrientation.right`, for example), even when another file's import would otherwise cover it.
- Inside `#expect`, give `allSatisfy` and the like a closure, not a key path: `#expect(items.allSatisfy(\.isDone))` does not compile.
- UI tests are XCTest and find elements by accessibility label and visible text. Changing copy or a VoiceOver label can break them, and the same strings are asserted in the view-model unit tests.

## The rules in `.claude/rules/ecc/swift/`

These are generic Swift rules that load for every `.swift` file. Several parts do not describe this project:

- `swift build` and `swift test`: this is an Xcode project, not a Swift package. Use the `xcodebuild` commands above.
- SwiftFormat and SwiftLint: neither is installed or configured.
- Swift 6 strict concurrency and actors for shared state: the app uses the MainActor-by-default setup described above.
- Dependency injection through default parameters: dependencies here are always passed explicitly from `AppDependencies`.
