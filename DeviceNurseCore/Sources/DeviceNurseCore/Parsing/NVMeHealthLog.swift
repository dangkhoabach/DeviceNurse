import Foundation

/// The health record an NVMe drive keeps about itself (the SMART / Health Information log page,
/// 512 bytes, little-endian). This type only knows where each figure sits and what the NVMe
/// specification says it means.
public struct NVMeHealthLog: Sendable, Equatable {
    /// One bit for each thing the drive itself calls critical; see `warnings`.
    public var criticalWarning: UInt8
    /// 0 when the drive reports none.
    public var temperatureKelvin: Int
    /// Spare capacity left, 0 to 100.
    public var availableSpare: Int
    /// The maker's estimate of the life used. 100 is the endurance the maker expected, not a
    /// failure; the value goes on to 255, which stands for "more than 254".
    public var percentageUsed: Int
    /// In units of 1,000 blocks of 512 bytes; 0 when not reported.
    public var dataUnitsRead: UInt64
    public var dataUnitsWritten: UInt64
    public var powerCycles: UInt64
    public var powerOnHours: UInt64
    public var unsafeShutdowns: UInt64
    public var mediaErrors: UInt64

    public static let byteCount = 512

    /// nil when `bytes` is too short to be the record.
    public init?(_ bytes: Data) {
        guard bytes.count >= 192 else { return nil }
        let bytes = [UInt8](bytes)
        // The counters are 16 bytes wide. One too large for 64 bits reads as the largest 64-bit number.
        func counter(_ offset: Int) -> UInt64 {
            guard bytes[(offset + 8)..<(offset + 16)].allSatisfy({ $0 == 0 }) else { return .max }
            return (0..<8).reversed().reduce(0) { $0 << 8 | UInt64(bytes[offset + $1]) }
        }
        criticalWarning = bytes[0]
        temperatureKelvin = Int(bytes[1]) | Int(bytes[2]) << 8
        availableSpare = Int(bytes[3])
        percentageUsed = Int(bytes[5])
        dataUnitsRead = counter(32)
        dataUnitsWritten = counter(48)
        powerCycles = counter(112)
        powerOnHours = counter(128)
        unsafeShutdowns = counter(144)
        mediaErrors = counter(160)
    }

    public var warnings: [DriveWarning] {
        DriveWarning.allCases.enumerated().filter { criticalWarning & (1 << $0.offset) != 0 }.map(\.element)
    }

    /// The lines a check shows for this drive.
    public var lines: [Line] {
        let bytesPerDataUnit = 512_000.0
        return [
            Line(.driveWear, .number(percentageUsed)),
            Line(.driveSpare, .number(availableSpare)),
            Line(.driveWarnings, .text(DriveWarning.text(warnings))),
            Line(.driveMediaErrors, .number(Double(mediaErrors))),
            Line(.driveWritten, Reading(dataUnitsWritten > 0 ? Double(dataUnitsWritten) * bytesPerDataUnit : nil)),
            Line(.driveRead, Reading(dataUnitsRead > 0 ? Double(dataUnitsRead) * bytesPerDataUnit : nil)),
            Line(.drivePowerOnHours, .number(Double(powerOnHours))),
            Line(.drivePowerCycles, .number(Double(powerCycles))),
            Line(.driveUnsafeShutdowns, .number(Double(unsafeShutdowns))),
            Line(.driveTemperature, Reading(temperatureKelvin > 0 ? temperatureKelvin - 273 : nil)),
        ]
    }

    /// The same lines when the record could not be read.
    public static func lines(_ reading: Reading) -> [Line] {
        [CheckID.driveWear, .driveSpare, .driveWarnings, .driveMediaErrors, .driveWritten, .driveRead, .drivePowerOnHours,
         .drivePowerCycles, .driveUnsafeShutdowns, .driveTemperature].map { Line($0, reading) }
    }
}

/// What a drive calls critical, in the order of the bits in its record.
public enum DriveWarning: String, Sendable, CaseIterable {
    /// The spare capacity is below the drive's own threshold.
    case spareBelowThreshold
    /// The temperature is past a threshold of the drive.
    case temperature
    /// Reliability is degraded by media or internal errors.
    case reliabilityDegraded
    /// The drive has made itself read-only.
    case readOnly
    /// The backup of its volatile memory has failed.
    case memoryBackupFailed
    /// Its persistent memory region is read-only or unreliable.
    case persistentMemoryUnreliable

    static let none = "none"

    static func text(_ warnings: [DriveWarning]) -> String {
        warnings.isEmpty ? none : warnings.map(\.rawValue).joined(separator: ",")
    }

    public static func list(_ text: String) -> [DriveWarning] {
        text.split(separator: ",").compactMap { DriveWarning(rawValue: String($0)) }
    }
}
