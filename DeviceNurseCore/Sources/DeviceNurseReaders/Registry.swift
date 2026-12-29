import Foundation
import IOKit

/// Reads single entries of the I/O registry.
enum Registry {
    static func property(_ entry: io_registry_entry_t, _ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    /// All properties of the first service of a class; `nil` when there is none.
    static func service(_ className: String) -> [String: Any]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(className))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS else { return nil }
        return properties?.takeRetainedValue() as? [String: Any]
    }

    static func property(path: String, _ key: String) -> Any? {
        let entry = IORegistryEntryFromPath(kIOMainPortDefault, path)
        guard entry != 0 else { return nil }
        defer { IOObjectRelease(entry) }
        return property(entry, key)
    }

    /// Text in the device tree is bytes, padded with zeros.
    static func text(_ value: Any?) -> String? {
        let text = if let data = value as? Data { String(decoding: data.prefix { $0 != 0 }, as: UTF8.self) } else { value as? String }
        return text.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Every value of each key, wherever in the registry it is. The entries that hold them have
    /// other class names on other models.
    static func values(of keys: [String]) -> [String: [Any]] {
        var iterator: io_iterator_t = 0
        guard IORegistryCreateIterator(kIOMainPortDefault, kIOServicePlane, IOOptionBits(kIORegistryIterateRecursively), &iterator) == KERN_SUCCESS
        else { return [:] }
        defer { IOObjectRelease(iterator) }
        var found: [String: [Any]] = [:]
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            for key in keys { if let value = property(entry, key) { found[key, default: []].append(value) } }
        }
        return found
    }
}

enum Sysctl {
    static func number(_ name: String) -> Int? {
        var value: Int64 = 0
        var size = MemoryLayout<Int64>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        // Little-endian: a 4-byte answer fills the low half and leaves the rest zero.
        return Int(value)
    }

    static func text(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &bytes, &size, nil, 0) == 0 else { return nil }
        return Registry.text(Data(bytes))
    }
}
