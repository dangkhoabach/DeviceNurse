import Foundation

public enum Unit: String, Sendable, Codable {
    case percent, bytes, celsius, hours, rpm, watts, dBm, megabitsPerSecond, degrees, lux, hertz, inches, days, minutes, megabytesPerSecond
}

/// Everything that is looked at, by the Mac itself or by a person. The raw values are stored in
/// saved checks and stay as they are.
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

    // Screen
    case screenPixels = "screen.pixels"
    case screenSize = "screen.size"
    case screenRate = "screen.rate"
    case screenHDR = "screen.hdr"
    case screenSpots = "screen.spots"
    case screenEvenness = "screen.evenness"
    case screenSmoothness = "screen.smoothness"
    case screenMeasuredRate = "screen.measuredRate"
    case screenBrightnessKeys = "screen.brightnessKeys"

    // Keys, trackpad and Touch ID
    case keyboardLayout = "keyboard.layout"
    case keys = "keyboard.keys"
    case keysAnswered = "keyboard.keysAnswered"
    case faultyKeys = "keyboard.faultyKeys"
    case keyboardBacklight = "keyboard.backlight"
    case trackpad = "keyboard.trackpad"
    case trackpadArea = "keyboard.trackpadArea"
    case touchID = "keyboard.touchID"

    // Sound and camera
    case speakers = "sound.speakers"
    case microphone = "sound.microphone"
    case soundMeasurement = "sound.measurement"
    case soundMeasured = "sound.measured"
    case headphones = "sound.headphones"
    case camera = "sound.camera"

    // Wi-Fi, Bluetooth and ports
    case wifi = "connections.wifi"
    case wifiSignal = "connections.wifiSignal"
    case wifiNoise = "connections.wifiNoise"
    case wifiRate = "connections.wifiRate"
    case wifiStandard = "connections.wifiStandard"
    case bluetooth = "connections.bluetooth"
    case portList = "connections.portList"
    case ports = "connections.ports"
    case portsAnswered = "connections.portsAnswered"

    // Sensors
    case temperatureSensors = "sensors.temperatureSensors"
    case hottestSensor = "sensors.hottest"
    case fans = "sensors.fans"
    case fanSpeed = "sensors.fanSpeed"
    case fanTopSpeed = "sensors.fanTopSpeed"
    case lidAngle = "sensors.lidAngle"
    case ambientLight = "sensors.ambientLight"
    case liquidInPort = "sensors.liquidInPort"
    case lidMovement = "sensors.lidMovement"
    case lightChange = "sensors.lightChange"
    case partsAndService = "sensors.partsAndService"

    // What only somebody who holds the Mac can see, or ask
    case bodyCase = "body.case"
    case bodyHinge = "body.hinge"
    case bodyScrews = "body.screws"
    case bodyCoating = "body.coating"
    case bodyStory = "body.story"

    // What macOS wrote down when something went wrong
    case panics = "incidents.panics"
    case restarts = "incidents.restarts"
    case crashes = "incidents.crashes"
    case hangs = "incidents.hangs"
    case incidentReach = "incidents.reach"

    // How it works when it has to work hard
    case loadProcessor = "load.processor"
    case loadGraphics = "load.graphics"
    case loadEnding = "load.ending"
    case loadDrive = "load.drive"
    case loadMinutes = "load.minutes"
    case loadProcessorKept = "load.processorKept"
    case loadGraphicsKept = "load.graphicsKept"
    case loadHottest = "load.hottest"
    case loadFanSpeed = "load.fanSpeed"
    case loadHeat = "load.heat"
    case driveWriteSpeed = "load.driveWriteSpeed"
    case driveReadSpeed = "load.driveReadSpeed"

    public var group: CheckGroup {
        CheckGroup(rawValue: String(rawValue.prefix { $0 != "." }))!
    }

    public var unit: Unit? {
        switch self {
        case .batteryCapacity, .batterySystemCapacity, .batteryCharge, .driveWear, .driveSpare, .trackpadArea, .loadProcessorKept, .loadGraphicsKept: .percent
        case .memory, .driveSize, .driveFree, .driveWritten, .driveRead: .bytes
        case .batteryTemperature, .driveTemperature, .hottestSensor, .loadHottest: .celsius
        case .drivePowerOnHours: .hours
        case .fanSpeed, .fanTopSpeed, .loadFanSpeed: .rpm
        case .chargerPower: .watts
        case .wifiSignal, .wifiNoise: .dBm
        case .wifiRate: .megabitsPerSecond
        case .lidAngle: .degrees
        case .ambientLight: .lux
        case .screenRate, .screenMeasuredRate: .hertz
        case .screenSize: .inches
        case .incidentReach: .days
        case .loadMinutes: .minutes
        case .driveWriteSpeed, .driveReadSpeed: .megabytesPerSecond
        default: nil
        }
    }

    /// Whether it takes the eyes, ears or hands of a person. The answer is a flag: fine, or not.
    public var isHandsOn: Bool {
        switch self {
        case .screenSpots, .screenEvenness, .screenSmoothness, .screenBrightnessKeys,
             .keys, .keyboardBacklight, .trackpad, .touchID,
             .speakers, .microphone, .soundMeasurement, .headphones, .camera,
             .ports, .lidMovement, .lightChange, .partsAndService,
             .bodyCase, .bodyHinge, .bodyScrews, .bodyCoating, .bodyStory: true
        default: false
        }
    }

    /// Only noted while a test runs: without one there is no such line.
    public var isNotedByTest: Bool {
        switch self {
        case .screenMeasuredRate, .keysAnswered, .faultyKeys, .trackpadArea, .soundMeasured, .portsAnswered: true
        default: group == .load && ![.loadProcessor, .loadGraphics, .loadDrive].contains(self)
        }
    }

    /// Tells one Mac from every other. Left out or shortened wherever a check leaves this Mac.
    public var isPrivate: Bool { self == .serialNumber }
}
