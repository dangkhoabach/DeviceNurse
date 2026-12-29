import DeviceNurseCore
import Foundation
import IOKit.hid

/// The angle of the lid, from the sensor's own reports. The device is opened directly: going
/// through the manager is refused.
public enum LidAngle {
    public static func read() -> Reading {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        // Sensor page, "Orientation: Device Orientation".
        IOHIDManagerSetDeviceMatching(manager, [kIOHIDPrimaryUsagePageKey: 0x20, kIOHIDPrimaryUsageKey: 0x8A] as CFDictionary)
        guard let device = (IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>)?.first else { return .notApplicable }
        guard IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { return .unreadable(.busy) }
        defer { IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone)) }
        for report in [LidAngleReport.hundredths, LidAngleReport.wholeDegrees] {
            var bytes = [UInt8](repeating: 0, count: 8)
            var length = CFIndex(bytes.count)
            guard IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, CFIndex(report), &bytes, &length) == kIOReturnSuccess,
                  let degrees = LidAngleReport.decode(Array(bytes.prefix(length))) else { continue }
            return .number(degrees)
        }
        return .unreadable(.missing)
    }
}
