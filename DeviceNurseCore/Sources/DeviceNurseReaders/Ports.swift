import Foundation
import IOKit

/// One socket of this Mac, with its name and whether something is plugged into it. Macs with Apple
/// silicon keep an entry for each, in the order of the sockets.
public struct Socket: Sendable, Equatable, Identifiable {
    public var id: String { name }
    /// "USB-C 2", "HDMI", "MagSafe 3": the names are the same in every language.
    public let name: String
    public let isUSBC: Bool
    public let isInUse: Bool
}

public enum Ports {
    /// Quick enough to ask several times a second.
    public static func read() -> [Socket] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOPort"), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [(kind: String, number: Int, isInUse: Bool)] = []
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            guard Registry.property(entry, "BuiltIn") as? Bool == true, let kind = Registry.property(entry, "PortTypeDescription") as? String else { continue }
            found.append((kind, Registry.property(entry, "PortNumber") as? Int ?? 1, Registry.property(entry, "ConnectionActive") as? Bool == true))
        }
        // USB-C first; of a kind there is only one of, the number says nothing.
        return found.sorted { ($0.kind == "USB-C" ? 0 : 1, $0.kind, $0.number) < ($1.kind == "USB-C" ? 0 : 1, $1.kind, $1.number) }.map { port in
            Socket(name: found.count { $0.kind == port.kind } > 1 ? "\(port.kind) \(port.number)" : port.kind, isUSBC: port.kind == "USB-C", isInUse: port.isInUse)
        }
    }
}
