import Foundation

/// The two feature reports of the lid's angle sensor: report 1 is in whole degrees, report 7 in
/// hundredths. Both hold a little-endian 16-bit number after the report's own number.
public enum LidAngleReport {
    public static let wholeDegrees: UInt8 = 1
    public static let hundredths: UInt8 = 7

    /// `nil` for a report this decoder does not know.
    public static func decode(_ bytes: [UInt8]) -> Double? {
        guard bytes.count >= 3 else { return nil }
        let raw = Double(UInt16(bytes[1]) | UInt16(bytes[2]) << 8)
        let degrees: Double
        switch bytes[0] {
        case wholeDegrees: degrees = raw
        case hundredths: degrees = raw / 100
        default: return nil
        }
        // A closed lid reads 0 and then wraps to just under 360.
        return degrees > 180 ? 0 : degrees
    }
}
