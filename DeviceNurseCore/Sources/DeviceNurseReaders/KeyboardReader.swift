import Carbon
import DeviceNurseCore
import IOKit

/// The keyboard that is part of this Mac.
public enum BuiltInKeyboard {
    /// The number macOS gives to a kind of keyboard; every key press carries it.
    public static let type: Int? = {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOHIDEventService"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            if Registry.property(entry, "Built-In") as? Bool == true, let type = Registry.property(entry, "alt_handler_id") as? Int { return type }
        }
        return nil
    }()

    public static var shape: KeyboardMap.Shape? {
        guard let type else { return nil }
        return switch Int(KBGetLayoutType(Int16(type))) {
        case kKeyboardANSI: .ansi
        case kKeyboardISO: .iso
        case kKeyboardJIS: .jis
        default: nil
        }
    }
}

enum KeyboardReader {
    static func read() -> [Line] {
        guard Mac.isLaptop else { return [CheckID.keyboardLayout, .keys, .keyboardBacklight, .trackpad, .touchID].map { Line($0, .notApplicable) } }
        let hasBacklight = Registry.values(of: ["KeyboardBacklight"])["KeyboardBacklight"]?.contains { $0 as? Bool == true } ?? false
        return [
            Line(.keyboardLayout, Reading(BuiltInKeyboard.shape?.rawValue)),
            Line(.keys, .unreadable(.notTried)),
            Line(.keyboardBacklight, hasBacklight ? .unreadable(.notTried) : .notApplicable),
            Line(.trackpad, .unreadable(.notTried)),
            // Whether there is a sensor is known only once it is asked.
            Line(.touchID, .unreadable(.notTried)),
        ]
    }
}
