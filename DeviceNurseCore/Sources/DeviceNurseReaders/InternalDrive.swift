import DeviceNurseCore
import Foundation
import IOKit

/// The internal drive and the health record it keeps. macOS hands the record to any program, no
/// administrator needed, through the plug-in a drive names in the I/O registry ("NVMe SMART
/// Capable"); the plug-in's interface is not in the SDK, so its functions are found by their place
/// in its table. Any step that fails leaves the drive without a record.
struct InternalDrive {
    var name: String?
    var bytes: Double?
    var log: NVMeHealthLog?
    /// The drive gives its record, but not now: it lets one program read at a time.
    var isBusy = false

    static func read() -> InternalDrive? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDevice"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var best: InternalDrive?
        while case let device = IOIteratorNext(iterator), device != 0 {
            defer { IOObjectRelease(device) }
            let connection = Registry.property(device, "Protocol Characteristics") as? [String: Any]
            guard connection?["Physical Interconnect Location"] as? String == "Internal" else { continue }
            // Without a disk in it this is an empty card reader.
            let size = IORegistryEntrySearchCFProperty(device, kIOServicePlane, "Size" as CFString, kCFAllocatorDefault, IOOptionBits(kIORegistryIterateRecursively))
            guard let bytes = size as? Double else { continue }
            let about = Registry.property(device, "Device Characteristics") as? [String: Any]
            var drive = InternalDrive(name: (about?["Product Name"] as? String)?.trimmingCharacters(in: .whitespaces), bytes: bytes)
            if let capable = smartCapable(from: device) {
                defer { IOObjectRelease(capable) }
                // Another program's reading takes a few milliseconds.
                for attempt in 0..<4 where drive.log == nil {
                    if attempt > 0 { Thread.sleep(forTimeInterval: 0.025) }
                    drive.log = healthRecord(of: capable).flatMap(NVMeHealthLog.init)
                }
                drive.isBusy = drive.log == nil
            }
            // A card in a built-in reader is internal too. The drive is the one with a record, or the larger one.
            if best == nil || (best?.log == nil && (drive.log != nil || bytes > best?.bytes ?? 0)) { best = drive }
        }
        return best
    }

    /// The entry that offers the record: the drive itself, or one of the few entries above it (its
    /// controller). Retained; nil when none does.
    private static func smartCapable(from device: io_service_t) -> io_service_t? {
        var entry = device
        IOObjectRetain(entry)
        for _ in 0..<4 {
            if Registry.property(entry, "NVMe SMART Capable") as? Bool == true { return entry }
            var parent: io_registry_entry_t = 0
            let found = IORegistryEntryGetParentEntry(entry, kIOServicePlane, &parent) == KERN_SUCCESS
            IOObjectRelease(entry)
            guard found, parent != 0 else { return nil }
            entry = parent
        }
        IOObjectRelease(entry)
        return nil
    }

    private typealias ReadData = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?) -> IOReturn
    private typealias Release = @convention(c) (UnsafeMutableRawPointer?) -> UInt32

    /// The 512 bytes of the drive's SMART / Health Information log.
    ///
    /// The interface starts like every COM interface (a reserved pointer,
    /// QueryInterface, AddRef, Release), then a version and a revision of
    /// two bytes each, then its functions, of which `SMARTReadData` is the
    /// first. With pointers of eight bytes that puts Release at byte 24 and
    /// SMARTReadData at byte 40 of the table.
    private static func healthRecord(of service: io_service_t) -> Data? {
        guard let plugInType = CFUUIDCreateFromString(nil, "AA0FA6F9-C2D6-457F-B10B-59A13253292F" as CFString),
              let smartInterface = CFUUIDCreateFromString(nil, "CCD1DB19-FD9A-4DAF-BF95-12454B230AB6" as CFString),
              // kIOCFPlugInInterfaceID, a C macro Swift can't see.
              let plugInInterface = CFUUIDCreateFromString(nil, "C244E858-109C-11D4-91D4-0050E4C6426F" as CFString) else { return nil }
        var plugIn: UnsafeMutablePointer<UnsafeMutablePointer<IOCFPlugInInterface>?>?
        var score: Int32 = 0
        guard IOCreatePlugInInterfaceForService(service, plugInType, plugInInterface, &plugIn, &score) == KERN_SUCCESS,
              let plugIn, let plugInTable = plugIn.pointee else { return nil }
        // Not the table's own Release: that leaves the connection to the
        // drive open, and the drive then refuses every later reading until
        // this app quits.
        defer { IODestroyPlugInInterface(plugIn) }

        var interface: LPVOID?
        guard plugInTable.pointee.QueryInterface(plugIn, CFUUIDGetUUIDBytes(smartInterface), &interface) == 0, let interface else { return nil }
        let table = interface.assumingMemoryBound(to: UnsafeMutableRawPointer.self).pointee
        defer { _ = table.load(fromByteOffset: 24, as: Release.self)(interface) }

        var record = Data(count: NVMeHealthLog.byteCount)
        let result = record.withUnsafeMutableBytes { table.load(fromByteOffset: 40, as: ReadData.self)(interface, $0.baseAddress) }
        return result == KERN_SUCCESS ? record : nil
    }
}
