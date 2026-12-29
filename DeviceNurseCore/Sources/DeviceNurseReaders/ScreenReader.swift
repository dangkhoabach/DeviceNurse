import AppKit
import DeviceNurseCore

/// The screen that is part of this Mac. One that is plugged in is not: it stays with its owner.
public enum BuiltInScreen {
    /// Not there while the lid is closed.
    @MainActor
    public static var current: NSScreen? { NSScreen.screens.first { CGDisplayIsBuiltin($0.displayID) != 0 } }

    /// From 0 to 1, as the brightness keys set it.
    @MainActor
    public static var brightness: Double? {
        var value: Float = -1
        guard let screen = current, let getBrightness, getBrightness(screen.displayID, &value) == 0, value >= 0 else { return nil }
        return Double(value)
    }

    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private static let getBrightness = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
        .flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: GetBrightness.self) }
}

extension NSScreen {
    var displayID: CGDirectDisplayID { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0 }
}

enum ScreenReader {
    private static let tests: [CheckID] = [.screenSpots, .screenEvenness, .screenSmoothness, .screenBrightnessKeys]

    @MainActor
    static func read() -> [Line] {
        let figures: [CheckID] = [.screenPixels, .screenSize, .screenRate, .screenHDR]
        guard !Mac.isVirtual, let screen = BuiltInScreen.current else {
            // With the lid closed macOS does not name the screen at all.
            return figures.map { Line($0, Mac.isLaptop ? .unreadable(.switchedOff) : .notApplicable) }
                + tests.map { Line($0, Mac.isLaptop ? .unreadable(.notTried) : .notApplicable) }
        }
        let id = screen.displayID, size = CGDisplayScreenSize(id)
        // The mode the panel itself has, not the one macOS scales to.
        let native: UInt32 = 0x0200_0000
        let mode = (CGDisplayCopyAllDisplayModes(id, nil) as? [CGDisplayMode])?.filter { $0.ioFlags & native != 0 }.max { $0.pixelWidth < $1.pixelWidth }
        let diagonal = (size.width * size.width + size.height * size.height).squareRoot() / 25.4
        return [
            Line(.screenPixels, Reading(mode.map { "\($0.pixelWidth) × \($0.pixelHeight)" })),
            Line(.screenSize, diagonal > 5 ? .number(diagonal) : .unreadable(.missing)),
            Line(.screenRate, .number(screen.maximumFramesPerSecond)),
            Line(.screenHDR, .flag(screen.maximumPotentialExtendedDynamicRangeColorComponentValue > 2)),
        ] + tests.map { Line($0, .unreadable(.notTried)) }
    }
}
