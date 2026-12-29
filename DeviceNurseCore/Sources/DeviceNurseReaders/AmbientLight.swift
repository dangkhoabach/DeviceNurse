import DeviceNurseCore
import Foundation
import IOKit

/// The light sensor beside the camera. Its entry has another name on other models, so it is looked
/// for once and then asked directly.
public enum AmbientLight {
    private static let entryID: UInt64? = {
        var iterator: io_iterator_t = 0
        guard IORegistryCreateIterator(kIOMainPortDefault, kIOServicePlane, IOOptionBits(kIORegistryIterateRecursively), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            var id: UInt64 = 0
            if Registry.property(entry, "CurrentLux") is Int, IORegistryEntryGetRegistryEntryID(entry, &id) == KERN_SUCCESS { return id }
        }
        return nil
    }()

    /// Not every model has one, and a Mac without it lacks nothing.
    public static var reading: Reading {
        guard let entryID else { return .notApplicable }
        let entry = IOServiceGetMatchingService(kIOMainPortDefault, IORegistryEntryIDMatching(entryID))
        guard entry != 0 else { return .unreadable(.missing) }
        defer { IOObjectRelease(entry) }
        return Reading(Registry.property(entry, "CurrentLux") as? Int)
    }
}
