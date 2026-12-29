import CoreGraphics
import DeviceNurseCore
import Foundation
import IOKit

/// Facts about this Mac that decide how others are read.
public enum Mac {
    /// Also true for an Intel build that runs translated.
    static let isAppleSilicon = Sysctl.number("hw.optional.arm64") == 1
    static let isVirtual = Sysctl.number("kern.hv_vmm_present") == 1
    static let identifier = Sysctl.text("hw.model")
    /// Only a laptop has a lid to report on.
    static let isLaptop = Registry.service("IOPMrootDomain")?["AppleClamshellState"] != nil
    /// A laptop or an iMac. With the lid closed a laptop has none for the moment.
    static var hasOwnScreen: Bool {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        guard !isVirtual, CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else { return false }
        return displays.prefix(Int(count)).contains { CGDisplayIsBuiltin($0) != 0 }
    }
}

enum IdentityReader {
    static func read(locks: SystemProfile?, rest: SystemProfile?) -> [Line] {
        let platform = Registry.service("IOPlatformExpertDevice") ?? [:]
        let known = Mac.identifier.flatMap { identifier in (try? ModelCatalog.load())?.model(identifier) }
        let ownName = Registry.text(Registry.property(path: "IODeviceTree:/product", "product-name"))
        let region = Registry.text(platform["region-info"])
        let partNumber = locks?.modelNumber ?? Registry.text(platform["model-number"]).flatMap { number in region.map { number + $0 } }
        let system = Sysctl.text("kern.osproductversion").map { version in Sysctl.text("kern.osversion").map { "\(version) (\($0))" } ?? version }
        let hasTwoKinds = (Sysctl.number("hw.nperflevels") ?? 1) > 1

        return [
            Line(.modelName, Reading(ownName ?? known?.names.joined(separator: " / "))),
            Line(.modelIdentifier, Reading(Mac.identifier)),
            Line(.partNumber, Reading(partNumber)),
            Line(.salesRegion, Reading(region)),
            Line(.serialNumber, Reading(platform[kIOPlatformSerialNumberKey] as? String)),
            Line(.chip, Reading(Sysctl.text("machdep.cpu.brand_string") ?? locks?.chip)),
            Line(.performanceCores, Reading(Sysctl.number(hasTwoKinds ? "hw.perflevel0.physicalcpu" : "hw.physicalcpu"))),
            Line(.efficiencyCores, hasTwoKinds ? Reading(Sysctl.number("hw.perflevel1.physicalcpu")) : .notApplicable),
            Line(.graphics, Reading(rest?.graphics)),
            Line(.graphicsCores, Mac.isAppleSilicon ? Reading(rest?.graphicsCores) : .notApplicable),
            Line(.memory, Reading(Sysctl.number("hw.memsize"))),
            Line(.memoryKind, Reading(rest?.memoryKind)),
            Line(.systemVersion, Reading(system)),
            Line(.newestSystem, Reading(known?.newestMacOS)),
            Line(.virtualMachine, .flag(Mac.isVirtual)),
        ]
    }
}
