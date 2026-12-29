import DeviceNurseCore
import Foundation

enum SystemProfiler {
    /// Asked for on its own, so that the locks do not wait for the rest.
    static let locks = ["SPHardwareDataType", "SPiBridgeDataType", "SPConfigurationProfileDataType"]
    /// Not `SPAirPortDataType`: it takes close to six seconds.
    static let rest = ["SPMemoryDataType", "SPDisplaysDataType", "SPNVMeDataType", "SPPowerDataType", "SPBluetoothDataType"]

    static func read(_ types: [String]) async -> SystemProfile? {
        var tool = Tool("/usr/sbin/system_profiler", "-json")
        tool.arguments += types
        guard case .text(let json) = await tool.run() else { return nil }
        return SystemProfile(json: Data(json.utf8))
    }
}
