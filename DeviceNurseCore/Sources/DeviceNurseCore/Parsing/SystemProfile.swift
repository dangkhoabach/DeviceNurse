import Foundation

/// What `system_profiler -json` says. Its keys and most of its values are names in the program,
/// not translated text, so they are the same whatever language the Mac is set to.
public struct SystemProfile: Sendable, Equatable {
    public enum ProfileKind: Sendable, Equatable {
        /// Put there by a management server.
        case managed
        /// Screen Time writes profiles of its own. They are nobody's management.
        case screenTime
        /// Installed by hand, or by an app.
        case other
    }

    public var activationLock: Bool?
    public var modelNumber: String?
    public var chip: String?
    /// Set on every Mac with Apple silicon or a T2 chip.
    public var hasSecurityChip: Bool
    public var isFullSecurity: Bool?
    public var memoryKind: String?
    public var graphics: String?
    public var graphicsCores: Int?
    public var driveSMART: Bool?
    public var batteryPercent: Int?
    public var batteryCondition: BatteryCondition?
    /// `false` when there is no Bluetooth controller; `nil` when it was not asked for.
    public var hasBluetooth: Bool?
    public var bluetoothIsOn: Bool?
    /// `nil` when profiles were not asked for or not answered.
    public var profiles: [ProfileKind]?

    /// nil when `json` is not what `system_profiler -json` prints.
    public init?(json: Data) {
        guard let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any] else { return nil }
        func items(_ type: String) -> [[String: Any]] { root[type] as? [[String: Any]] ?? [] }

        let hardware = items("SPHardwareDataType").first ?? [:]
        activationLock = switch hardware["activation_lock_status"] as? String {
        case "activation_lock_enabled": true
        case "activation_lock_disabled": false
        default: nil
        }
        modelNumber = hardware["model_number"] as? String
        chip = hardware["chip_type"] as? String ?? hardware["cpu_type"] as? String

        let bridge = items("SPiBridgeDataType").first ?? [:]
        hasSecurityChip = !bridge.isEmpty
        isFullSecurity = (bridge["ibridge_secure_boot"] as? String).map { $0 == "Full Security" }

        // Apple silicon describes its memory once; an Intel Mac lists the slots one level down.
        let memory = items("SPMemoryDataType").first ?? [:]
        let slot = (memory["_items"] as? [[String: Any]])?.first { ($0["dimm_type"] as? String).map { $0 != "empty" } ?? false }
        // A virtual machine answers "unknown".
        let named = { (key: String) in ((memory[key] ?? slot?[key]) as? String).flatMap { $0.lowercased() == "unknown" ? nil : $0 } }
        memoryKind = named("dimm_type").map { kind in named("dimm_manufacturer").map { "\(kind), \($0)" } ?? kind }

        let cards = items("SPDisplaysDataType")
        let names = cards.compactMap { $0["sppci_model"] as? String }
        graphics = names.isEmpty ? nil : names.joined(separator: " + ")
        graphicsCores = cards.compactMap { ($0["sppci_cores"] as? String).flatMap(Int.init) }.first

        let drives = items("SPNVMeDataType").flatMap { $0["_items"] as? [[String: Any]] ?? [] }
        let inside = drives.first { $0["detachable_drive"] as? String == "no" }
        driveSMART = switch inside?["smart_status"] as? String {
        case "Verified": true
        case "Failing": false
        default: nil
        }

        let power = items("SPPowerDataType").first { $0["sppower_battery_health_info"] != nil }
        let health = power?["sppower_battery_health_info"] as? [String: Any]
        batteryCondition = (health?["sppower_battery_health"] as? String).flatMap(BatteryCondition.init(systemProfiler:))
        batteryPercent = (health?["sppower_battery_health_maximum_capacity"] as? String).flatMap { Int($0.filter(\.isNumber)) }

        let controller = items("SPBluetoothDataType").first?["controller_properties"] as? [String: Any]
        if root["SPBluetoothDataType"] != nil { hasBluetooth = controller != nil }
        bluetoothIsOn = switch controller?["controller_state"] as? String {
        case "attrib_on": true
        case "attrib_off": false
        default: nil
        }

        // No profiles at all is an empty list; a list that is not there was not read.
        if root["SPConfigurationProfileDataType"] != nil {
            profiles = items("SPConfigurationProfileDataType")
                .filter { ($0["_name"] as? String)?.contains("provprofiles") != true }
                .flatMap { $0["_items"] as? [[String: Any]] ?? [] }
                .map(Self.kind(of:))
        }
    }

    private static func kind(of profile: [String: Any]) -> ProfileKind {
        let source = (profile["spconfigprofile_install_source"] as? String ?? "").lowercased()
        let identifier = profile["spconfigprofile_profile_identifier"] as? String ?? ""
        if source == "screentime" || identifier.contains("digital_health_restrictions") { return .screenTime }
        let payloads = profile["_items"] as? [[String: Any]] ?? []
        // The profile that enrolls a Mac carries a payload of this type, however it got there.
        if source.contains("mdm") || payloads.contains(where: { $0["_name"] as? String == "com.apple.mdm" }) { return .managed }
        return .other
    }
}
