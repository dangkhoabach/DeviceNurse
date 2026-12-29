@testable import DeviceNurseCore
import Foundation
import Testing

private func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: nil))
    return try Data(contentsOf: url)
}

struct SystemProfileTests {
    @Test func readsAMacBookProWithAppleSilicon() throws {
        let profile = try #require(SystemProfile(json: fixture("profile-m3-pro-macos27.json")))
        #expect(profile.activationLock == true)
        #expect(profile.modelNumber == "MRX33LL/A")
        #expect(profile.chip == "Apple M3 Pro")
        #expect(profile.hasSecurityChip)
        #expect(profile.isFullSecurity == true)
        #expect(profile.memoryKind == "LPDDR5, Micron")
        #expect(profile.graphics == "Apple M3 Pro")
        #expect(profile.graphicsCores == 14)
        #expect(profile.driveSMART == true)
        #expect(profile.batteryPercent == 100)
        #expect(profile.batteryCondition == .good)
        #expect(profile.hasBluetooth == true)
        #expect(profile.bluetoothIsOn == true)
        // Screen Time's profiles are no management, and neither is one installed by hand.
        #expect(profile.profiles == [.screenTime, .screenTime, .other])
    }

    @Test func findsAManagedMac() throws {
        let json = #"""
        {"SPConfigurationProfileDataType": [{"_name": "spconfigprofile_section_deviceconfigprofiles", "_items": [
          {"_name": "Management", "spconfigprofile_install_source": "Manual", "_items": [{"_name": "com.apple.mdm"}]},
          {"_name": "Wi-Fi", "spconfigprofile_install_source": "MDM", "_items": [{"_name": "com.apple.wifi.managed"}]}]},
          {"_name": "spconfigprofile_section_provprofiles", "_items": [{"_name": "Team"}]}]}
        """#
        #expect(SystemProfile(json: Data(json.utf8))?.profiles == [.managed, .managed])
    }

    @Test func readsAnIntelMacWithTwoGraphicsCards() throws {
        let json = #"""
        {"SPHardwareDataType": [{"cpu_type": "6-Core Intel Core i7", "machine_model": "MacBookPro16,1"}],
         "SPiBridgeDataType": [],
         "SPDisplaysDataType": [{"sppci_model": "Intel UHD Graphics 630"}, {"sppci_model": "AMD Radeon Pro 5300M"}],
         "SPMemoryDataType": [{"_items": [{"dimm_type": "empty"}, {"dimm_type": "DDR4", "dimm_manufacturer": "Example"}]}]}
        """#
        let profile = try #require(SystemProfile(json: Data(json.utf8)))
        #expect(profile.activationLock == nil)
        #expect(!profile.hasSecurityChip)
        #expect(profile.graphics == "Intel UHD Graphics 630 + AMD Radeon Pro 5300M")
        #expect(profile.graphicsCores == nil)
        #expect(profile.memoryKind == "DDR4, Example")
        // Not asked for is not the same as none.
        #expect(profile.profiles == nil)
        #expect(profile.hasBluetooth == nil)
    }

    @Test func aVirtualMachineHasNoKindOfMemory() {
        let json = #"{"SPMemoryDataType": [{"dimm_type": "unknown", "dimm_manufacturer": "Unknown"}]}"#
        let profile = SystemProfile(json: Data(json.utf8))
        #expect(profile != nil)
        #expect(profile?.memoryKind == nil)
    }

    @Test func noProfilesIsAnAnswer() {
        #expect(SystemProfile(json: Data(#"{"SPConfigurationProfileDataType": []}"#.utf8))?.profiles == [])
    }

    @Test(arguments: ["", "{", "[]", "not json", "null"])
    func brokenOutputIsNoProfile(json: String) {
        #expect(SystemProfile(json: Data(json.utf8)) == nil)
    }

    @Test(arguments: [
        #"{"SPHardwareDataType": "gone"}"#,
        #"{"SPHardwareDataType": [{"activation_lock_status": 1, "model_number": []}], "SPNVMeDataType": [{"_items": {}}]}"#,
        #"{"SPPowerDataType": [{"sppower_battery_health_info": {"sppower_battery_health": "Splendid", "sppower_battery_health_maximum_capacity": "?"}}]}"#,
    ])
    func unknownAnswersStayUnknown(json: String) throws {
        let profile = try #require(SystemProfile(json: Data(json.utf8)))
        #expect(profile.activationLock == nil)
        #expect(profile.driveSMART == nil)
        #expect(profile.batteryCondition == nil)
        #expect(profile.batteryPercent == nil)
    }
}

struct BatteryRecordTests {
    private func reading(_ id: CheckID, _ registry: [String: Any]) -> Reading? {
        BatteryRecord(registry: registry).lines.first { $0.id == id }?.reading
    }

    @Test func readsAppleSilicon() {
        let registry: [String: Any] = [
            "CycleCount": 612, "DesignCycleCount9C": 1_000, "CurrentCapacity": 55, "MaxCapacity": 100, "ExternalConnected": true,
            "BatteryData": ["DesignCapacity": 6_249, "NominalChargeCapacity": 4_874, "AppleRawMaxCapacity": 4_700],
            "AdapterDetails": ["Name": "70W USB-C Power Adapter", "Watts": 70],
        ]
        #expect(reading(.batteryCapacity, registry)?.number.map { ($0 * 10).rounded() / 10 } == 78)
        #expect(reading(.batteryCycles, registry) == .number(612))
        #expect(reading(.batteryDesignCycles, registry) == .number(1_000))
        #expect(reading(.batteryCharge, registry) == .number(55))
        #expect(reading(.charger, registry) == .text("70W USB-C Power Adapter"))
        #expect(reading(.chargerPower, registry) == .number(70))
    }

    @Test func readsIntelInMilliampereHours() {
        let registry: [String: Any] = ["CycleCount": 300, "DesignCapacity": 8_790, "MaxCapacity": 7_032, "CurrentCapacity": 3_516]
        #expect(reading(.batteryCapacity, registry) == .number(80))
        #expect(reading(.batteryCharge, registry) == .number(50))
        #expect(reading(.batteryDesignCycles, registry) == .unreadable(.missing))
        #expect(reading(.charger, registry) == .notApplicable)
    }

    /// On Apple silicon "MaxCapacity" is a percentage. Held against mAh it would call any battery dead.
    @Test func neverMixesPercentAndCapacity() {
        #expect(reading(.batteryCapacity, ["MaxCapacity": 100, "BatteryData": ["DesignCapacity": 6_249]]) == .unreadable(.missing))
    }

    @Test func aNewBatteryIsNotOverAHundred() {
        #expect(reading(.batteryCapacity, ["BatteryData": ["DesignCapacity": 6_249, "NominalChargeCapacity": 6_378]]) == .number(100))
    }

    @Test func missingAndSenselessNumbersAreUnreadable() {
        #expect(BatteryRecord(registry: [:]).capacityPercent == nil)
        #expect(BatteryRecord(registry: ["DesignCapacity": 0, "MaxCapacity": 0, "CurrentCapacity": 0]).capacityPercent == nil)
        #expect(reading(.batteryCycles, ["CycleCount": "many"]) == .unreadable(.missing))
    }
}

struct NVMeHealthLogTests {
    private func record(_ change: (inout [UInt8]) -> Void = { _ in }) -> Data {
        var bytes = [UInt8](repeating: 0, count: NVMeHealthLog.byteCount)
        bytes[1] = 0x31; bytes[2] = 0x01 // 305 K
        bytes[3] = 100; bytes[4] = 99; bytes[5] = 1
        bytes[48] = 0x10; bytes[49] = 0x27 // 10,000 units written
        bytes[128] = 200 // hours
        bytes[144] = 50 // unsafe shutdowns
        change(&bytes)
        return Data(bytes)
    }

    private func reading(_ id: CheckID, _ data: Data) -> Reading? {
        NVMeHealthLog(data)?.lines.first { $0.id == id }?.reading
    }

    @Test func readsTheRecord() {
        #expect(reading(.driveTemperature, record()) == .number(32))
        #expect(reading(.driveSpare, record()) == .number(100))
        #expect(reading(.driveWear, record()) == .number(1))
        #expect(reading(.driveWritten, record()) == .number(5_120_000_000.0))
        #expect(reading(.driveRead, record()) == .unreadable(.missing))
        #expect(reading(.drivePowerOnHours, record()) == .number(200))
        #expect(reading(.driveUnsafeShutdowns, record()) == .number(50))
        #expect(reading(.driveWarnings, record()) == .text("none"))
    }

    @Test func namesEveryWarningBit() {
        for (bit, warning) in DriveWarning.allCases.enumerated() {
            #expect(NVMeHealthLog(record { $0[0] = 1 << bit })?.warnings == [warning])
        }
        let two = reading(.driveWarnings, record { $0[0] = 0b1010 })
        #expect(two == .text("temperature,readOnly"))
        #expect(two?.text.map(DriveWarning.list) == [.temperature, .readOnly])
    }

    @Test func aShortRecordIsNoRecord() {
        #expect(NVMeHealthLog(Data()) == nil)
        #expect(NVMeHealthLog(record().prefix(191)) == nil)
    }

    @Test func acceptsASliceAndACounterBeyond64Bits() {
        #expect(NVMeHealthLog((Data([9, 9]) + record()).dropFirst(2))?.percentageUsed == 1)
        #expect(NVMeHealthLog(record { $0[168] = 1 })?.mediaErrors == .max)
    }

    @Test func aBusyDriveHasEveryLineAndNoVerdict() {
        let lines = NVMeHealthLog.lines(.unreadable(.busy))
        #expect(lines.map(\.id) == NVMeHealthLog(record())?.lines.map(\.id))
        #expect(Rules(purpose: .buying).judge(.storage, in: lines) == .untested)
    }
}

struct LockSignsTests {
    @Test func readsEnrollment() {
        let free = EnrollmentStatus(output: "Enrolled via DEP: No\nMDM enrollment: No\n")
        #expect(free.isAutomated == false && free.isEnrolled == false)
        let managed = EnrollmentStatus(output: "Enrolled via DEP: Yes\nMDM enrollment: Yes (User Approved)\nMDM server: https://mdm.example.com/")
        #expect(managed.isAutomated == true && managed.isEnrolled == true)
        let odd = EnrollmentStatus(output: "profiles: command failed")
        #expect(odd.isAutomated == nil && odd.isEnrolled == nil)
    }

    @Test func onlyTellingTracesCount() {
        #expect(EnrollmentTraces.count(in: [".cloudConfigNoActivationRecord", ".profilesAreInstalled", "com.apple.mdm.depnag.plist"]) == 0)
        #expect(EnrollmentTraces.count(in: [".cloudConfigRecordNotFound"]) == 0)
        #expect(EnrollmentTraces.count(in: [".cloudConfigHasActivationRecord", ".cloudConfigRecordFound"]) == 2)
    }

    @Test func findsBlockedServers() {
        let text = """
        127.0.0.1\tlocalhost
        # 0.0.0.0 iprofiles.apple.com
        0.0.0.0 mdmenrollment.apple.com  IPROFILES.apple.com # why
        0.0.0.0 iprofiles.apple.com
        0.0.0.0 ads.example.com notalbert.apple.com
        """
        #expect(HostsFile.blockedServers(in: text) == ["mdmenrollment.apple.com", "iprofiles.apple.com"])
        #expect(HostsFile.blockedServers(in: "0.0.0.0 gdmf.apple.com\r\n0.0.0.0 albert.apple.com\r\n").count == 2)
        #expect(HostsFile.blockedServers(in: "").isEmpty)
        #expect(HostsFile.blockedServers(in: "gdmf.apple.com").isEmpty)
    }

    @Test func readsTheAnswersOfSmallTools() {
        #expect(ToolAnswer.fileVault("FileVault is On.\n") == true)
        #expect(ToolAnswer.fileVault("FileVault is Off.\nDeferred enablement appears to be active") == false)
        #expect(ToolAnswer.fileVault("Error") == nil)
        #expect(ToolAnswer.systemIntegrity("System Integrity Protection status: enabled.") == true)
        #expect(ToolAnswer.systemIntegrity("System Integrity Protection status: disabled.") == false)
        #expect(ToolAnswer.systemIntegrity("System Integrity Protection status: unknown (Custom Configuration).\n\nConfiguration:") == false)
        #expect(ToolAnswer.systemIntegrity("System Integrity Protection status: enabled (Custom Configuration).") == false)
        #expect(ToolAnswer.systemIntegrity("Authenticated Root status: enabled") == true)
        #expect(ToolAnswer.systemIntegrity("status: unknown") == nil)
        #expect(ToolAnswer.accounts("_www   70\nguest  201\nalex   501\nsam    502\nnobody -2\n") == 2)
        #expect(ToolAnswer.accounts("eDSPermissionError") == nil)
    }

    @Test func readsTheLid() throws {
        #expect(LidAngleReport.decode([7, 0xA0, 0x2D, 0, 0]) == 116.8)
        #expect(LidAngleReport.decode([1, 90, 0]) == 90)
        #expect(LidAngleReport.decode([1, 0x67, 0x01]) == 0)
        #expect(LidAngleReport.decode([2, 90, 0]) == nil)
        #expect(LidAngleReport.decode([1]) == nil)
    }
}

/// The test data is public. Nothing in it may tell which Mac it came from.
struct FixturePrivacyTests {
    @Test func noFixtureNamesAMacOrAPerson() throws {
        let folder = try #require(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        #expect(!files.isEmpty)
        let telling = [
            "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}",
            "([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}", "/Users/(?!example)", "(?i)serial",
        ]
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for pattern in telling { #expect(text.range(of: pattern, options: .regularExpression) == nil, "\(file.lastPathComponent)") }
        }
    }
}
