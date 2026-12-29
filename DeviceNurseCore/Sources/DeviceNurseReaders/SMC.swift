import Foundation
import IOKit

/// Reads the system management controller: fans, and on some models temperatures. There is no
/// framework for it. This only ever reads.
final class SMC {
    /// Processor temperatures, on the models that have them here.
    static let processorKeys = ["TC0P", "TC0D", "TC0E", "TC0F", "TCXC"]

    private var connection: io_connect_t = 0

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        // The parameters have to match a C layout byte for byte. Laid out differently, every call
        // would still succeed and read nonsense, so that is ruled out before the first one.
        guard MemoryLayout<Parameters>.stride == 80, IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
    }

    deinit { IOServiceClose(connection) }

    /// The value of a four-letter key; `nil` when this Mac does not have it.
    func number(_ key: String) -> Double? {
        var question = Parameters()
        question.key = key.utf8.prefix(4).reduce(0) { $0 << 8 | UInt32($1) }
        question.command = Command.describe
        guard let about = call(&question), about.info.size > 0 else { return nil }
        question.info.size = about.info.size
        question.command = Command.read
        guard let answer = call(&question) else { return nil }
        let bytes = withUnsafeBytes(of: answer.bytes) { Array($0.prefix(Int(about.info.size))) }
        return Self.decode(bytes, type: about.info.type)
    }

    /// Apple silicon answers in ordinary little-endian floats, older Macs in fixed-point formats.
    static func decode(_ bytes: [UInt8], type: UInt32) -> Double? {
        let name = String(decoding: (0..<4).map { UInt8(truncatingIfNeeded: type >> (24 - $0 * 8)) }, as: UTF8.self)
        switch (name, bytes.count) {
        case ("flt ", 4): return Double(Float(bitPattern: bytes.reversed().reduce(0) { $0 << 8 | UInt32($1) }))
        case ("sp78", 2): return Double(Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1]))) / 256
        case ("fpe2", 2): return Double(UInt16(bytes[0]) << 8 | UInt16(bytes[1])) / 4
        case ("ui8 ", 1): return Double(bytes[0])
        default: return nil
        }
    }

    private enum Command {
        static let read: UInt8 = 5
        static let describe: UInt8 = 9
    }

    private struct Parameters {
        struct Version { var major: UInt8 = 0, minor: UInt8 = 0, build: UInt8 = 0, reserved: UInt8 = 0, release: UInt16 = 0 }
        struct Limits { var version: UInt16 = 0, length: UInt16 = 0, cpu: UInt32 = 0, gpu: UInt32 = 0, memory: UInt32 = 0 }
        struct Info { var size: UInt32 = 0, type: UInt32 = 0, attributes: UInt8 = 0 }
        var key: UInt32 = 0
        var version = Version()
        var limits = Limits()
        var info = Info()
        var padding: UInt16 = 0
        var result: UInt8 = 0
        var status: UInt8 = 0
        var command: UInt8 = 0
        var data: UInt32 = 0
        var bytes: (UInt64, UInt64, UInt64, UInt64) = (0, 0, 0, 0)
    }

    private func call(_ input: inout Parameters) -> Parameters? {
        var output = Parameters()
        var size = MemoryLayout<Parameters>.stride
        let result = IOConnectCallStructMethod(connection, 2, &input, size, &output, &size)
        return result == KERN_SUCCESS && output.result == 0 ? output : nil
    }
}
