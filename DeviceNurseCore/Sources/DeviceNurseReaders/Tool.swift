import DeviceNurseCore
import Foundation

/// Runs one of the tools macOS comes with: by its full path, without a shell, and never with more
/// rights than the app has.
struct Tool: Sendable {
    var path: String
    var arguments: [String]

    init(_ path: String, _ arguments: String...) {
        self.path = path
        self.arguments = arguments
    }

    enum Output: Sendable {
        case text(String)
        case failed(ReadFailure)
    }

    func run(within seconds: TimeInterval = 5) async -> Output {
        await offMain { runAndWait(seconds) }
    }

    private func runAndWait(_ seconds: TimeInterval) -> Output {
        guard FileManager.default.isExecutableFile(atPath: path) else { return .failed(.missing) }
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return .failed(.missing) }

        guard let data = Self.readAll(output.fileHandleForReading.fileDescriptor, until: Date(timeIntervalSinceNow: seconds)) else {
            kill(process.processIdentifier, SIGKILL)
            return .failed(.timedOut)
        }
        process.waitUntilExit()
        // Some of these tools end with an error and still print a usable answer, and the other way
        // round: what is printed decides, not the exit code.
        let text = String(decoding: data, as: UTF8.self)
        return text.isEmpty ? .failed(.missing) : .text(text)
    }

    /// Everything written until the other end is closed; `nil` when that takes too long. Reading
    /// stops by itself, since a program the tool started can keep the pipe open after the tool is gone.
    static func readAll(_ descriptor: Int32, until deadline: Date) -> Data? {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 65_536)
        while true {
            let left = deadline.timeIntervalSinceNow
            guard left > 0 else { return nil }
            var ready = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
            guard poll(&ready, 1, Int32((left * 1_000).rounded(.up))) > 0 else { continue }
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            guard count > 0 else { return data }
            data.append(contentsOf: buffer[..<count])
        }
    }
}

extension Tool.Output {
    /// The answer, read by `parse`. Text that `parse` does not know is reported as such.
    func reading(_ parse: (String) -> Bool?) -> Reading {
        switch self {
        case .failed(let failure): .unreadable(failure)
        case .text(let text): parse(text).map { .flag($0) } ?? .unreadable(.notUnderstood)
        }
    }
}

/// Runs work that blocks its thread away from the main thread and from Swift's own small pool.
func offMain<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
    await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: work()) }
    }
}
