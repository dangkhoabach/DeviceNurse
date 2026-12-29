import Foundation

public enum Unit: String, Sendable, Codable {
    case percent, bytes, celsius, hours, rpm, watts, dBm, megabitsPerSecond, degrees, lux
}

/// Everything that is read without anybody's help. The raw values are stored in saved checks and
/// stay as they are.
public enum CheckID: String, Sendable, Codable, CaseIterable {
    // Locks and management
    case activationLock = "locks.activationLock"
    case mdmEnrollment = "locks.mdmEnrollment"
    case automatedEnrollment = "locks.automatedEnrollment"
    case enrollmentTraces = "locks.enrollmentTraces"
    case blockedAppleServers = "locks.blockedAppleServers"
    case managedProfiles = "locks.managedProfiles"
    case otherProfiles = "locks.otherProfiles"
    case screenTimeProfiles = "locks.screenTimeProfiles"
    case findMy = "locks.findMy"
    case fileVault = "locks.fileVault"
    case systemIntegrity = "locks.systemIntegrity"
    case secureBoot = "locks.secureBoot"
    case signedSystemVolume = "locks.signedSystemVolume"
    case userAccounts = "locks.userAccounts"

    // What this Mac is
    case modelName = "identity.modelName"
    case modelIdentifier = "identity.modelIdentifier"
    case partNumber = "identity.partNumber"
    case salesRegion = "identity.salesRegion"
    case serialNumber = "identity.serialNumber"
    case chip = "identity.chip"
    case performanceCores = "identity.performanceCores"
    case efficiencyCores = "identity.efficiencyCores"
    case graphics = "identity.graphics"
    case graphicsCores = "identity.graphicsCores"
    case memory = "identity.memory"
    case memoryKind = "identity.memoryKind"
    case systemVersion = "identity.systemVersion"
    case newestSystem = "identity.newestSystem"
    case virtualMachine = "identity.virtualMachine"

    // Battery and power
    case batteryCapacity = "battery.capacity"
    case batterySystemCapacity = "battery.systemCapacity"
    case batteryCycles = "battery.cycles"
    case batteryDesignCycles = "battery.designCycles"
    case batteryCondition = "battery.condition"
    case batteryCharge = "battery.charge"
    case batteryTemperature = "battery.temperature"
    case charger = "battery.charger"
    case chargerPower = "battery.chargerPower"

    // Internal drive
    case driveModel = "storage.model"
    case driveSize = "storage.size"
    case driveFree = "storage.free"
    case driveSMART = "storage.smart"
    case driveWear = "storage.wear"
    case driveSpare = "storage.spare"
    case driveWarnings = "storage.warnings"
    case driveMediaErrors = "storage.mediaErrors"
    case driveWritten = "storage.written"
    case driveRead = "storage.read"
    case drivePowerOnHours = "storage.powerOnHours"
    case drivePowerCycles = "storage.powerCycles"
    case driveUnsafeShutdowns = "storage.unsafeShutdowns"
    case driveTemperature = "storage.temperature"

    // Wi-Fi and Bluetooth
    case wifi = "connections.wifi"
    case wifiSignal = "connections.wifiSignal"
    case wifiNoise = "connections.wifiNoise"
    case wifiRate = "connections.wifiRate"
    case wifiStandard = "connections.wifiStandard"
    case bluetooth = "connections.bluetooth"

    // Sensors
    case temperatureSensors = "sensors.temperatureSensors"
    case hottestSensor = "sensors.hottest"
    case fans = "sensors.fans"
    case fanSpeed = "sensors.fanSpeed"
    case fanTopSpeed = "sensors.fanTopSpeed"
    case lidAngle = "sensors.lidAngle"
    case ambientLight = "sensors.ambientLight"
    case liquidInPort = "sensors.liquidInPort"

    public var group: CheckGroup {
        CheckGroup(rawValue: String(rawValue.prefix { $0 != "." }))!
    }

    public var unit: Unit? {
        switch self {
        case .batteryCapacity, .batterySystemCapacity, .batteryCharge, .driveWear, .driveSpare: .percent
        case .memory, .driveSize, .driveFree, .driveWritten, .driveRead: .bytes
        case .batteryTemperature, .driveTemperature, .hottestSensor: .celsius
        case .drivePowerOnHours: .hours
        case .fanSpeed, .fanTopSpeed: .rpm
        case .chargerPower: .watts
        case .wifiSignal, .wifiNoise: .dBm
        case .wifiRate: .megabitsPerSecond
        case .lidAngle: .degrees
        case .ambientLight: .lux
        default: nil
        }
    }

    /// Tells one Mac from every other. Left out or shortened wherever a check leaves this Mac.
    public var isPrivate: Bool { self == .serialNumber }
}
