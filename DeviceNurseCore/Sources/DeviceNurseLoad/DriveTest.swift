import DeviceNurseCore
import Foundation

/// Writes a file, reads it back and holds it against what was written. The one thing in this app
/// that writes to the drive of the Mac, so it only runs when somebody asks for it.
///
/// The file loses its name as soon as it is open: whatever happens after that, a cancelled test or a
/// Mac that goes off, macOS gives the space back by itself.
public enum DriveTest {
    public struct Result: Sendable, Equatable {
        /// Whether everything came back as it was written.
        public var isIntact: Bool
        public var bytesWrittenPerSecond, bytesReadPerSecond: Double?

        public var lines: [Line] {
            func speed(_ id: CheckID, _ bytes: Double?) -> [Line] { bytes.map { [Line(id, .number($0 / 1e6))] } ?? [] }
            return [Line(.loadDrive, .flag(isIntact))] + speed(.driveWriteSpeed, bytesWrittenPerSecond) + speed(.driveReadSpeed, bytesReadPerSecond)
        }
    }

    public enum Obstacle: Error, Equatable {
        case noRoom, notAllowed, cancelled
    }

    public static let size = 1 << 30
    /// Never the last free space of a drive.
    public static let roomNeeded = 5_000_000_000
    static let piece = 4 << 20

    /// Off the main thread. `progress` goes from 0 to 1.
    public static func run(size: Int = size, roomNeeded: Int = roomNeeded, in folder: URL = .temporaryDirectory, progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws(Obstacle) -> Result {
        let work = Task.detached(priority: .userInitiated) { () -> Swift.Result<Result, Obstacle> in
            Swift.Result { () throws(Obstacle) in try test(size, roomNeeded, folder, progress) }
        }
        return try await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }.get()
    }

    private static func test(_ size: Int, _ roomNeeded: Int, _ folder: URL, _ progress: (Double) -> Void) throws(Obstacle) -> Result {
        var space = statfs()
        guard statfs(folder.path, &space) == 0 else { throw .notAllowed }
        guard Int(space.f_bavail) * Int(space.f_bsize) >= max(roomNeeded, size) else { throw .noRoom }

        let path = folder.appending(path: "DeviceNurse-" + UUID().uuidString).path
        let file = open(path, O_RDWR | O_CREAT | O_EXCL, 0o600)
        guard file >= 0 else { throw .notAllowed }
        unlink(path)
        defer { close(file) }
        // Straight to the drive and back: the memory of the Mac would answer for it otherwise.
        _ = fcntl(file, F_NOCACHE, 1)

        let words = piece / 8, pieces = size / piece
        let pattern = UnsafeMutablePointer<UInt64>.allocate(capacity: words), page = Int(getpagesize())
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: piece, alignment: page)
        defer { pattern.deallocate(); buffer.deallocate() }
        var noise = Noise(seed: 3)
        for word in 0..<words { pattern[word] = noise.next() }
        let content = buffer.bindMemory(to: UInt64.self, capacity: words)
        // No two pieces are alike: a drive that stores the same thing once would be too fast.
        func key(_ index: Int) -> UInt64 { UInt64(index + 1) &* 0x9E37_79B9_7F4A_7C15 }

        let clock = ContinuousClock()
        var writing = Duration.zero, reading = Duration.zero
        for index in 0..<pieces {
            guard !Task.isCancelled else { throw .cancelled }
            let key = key(index)
            for word in 0..<words { content[word] = pattern[word] ^ key }
            let start = clock.now
            guard pwrite(file, buffer, piece, off_t(index * piece)) == piece else {
                if errno == ENOSPC || errno == EDQUOT { throw .noRoom }
                return Result(isIntact: false)
            }
            writing += clock.now - start
            progress(Double(index + 1) / Double(2 * pieces))
        }
        let start = clock.now
        // Asks the drive to finish, not only macOS.
        if fcntl(file, F_FULLFSYNC) != 0 { fsync(file) }
        writing += clock.now - start

        for index in 0..<pieces {
            guard !Task.isCancelled else { throw .cancelled }
            let start = clock.now
            guard pread(file, buffer, piece, off_t(index * piece)) == piece else { return Result(isIntact: false) }
            reading += clock.now - start
            let key = key(index)
            var difference: UInt64 = 0
            for word in 0..<words { difference |= content[word] ^ pattern[word] ^ key }
            guard difference == 0 else { return Result(isIntact: false) }
            progress(0.5 + Double(index + 1) / Double(2 * pieces))
        }
        let bytes = Double(pieces * piece)
        return Result(isIntact: true, bytesWrittenPerSecond: bytes / (writing / .seconds(1)), bytesReadPerSecond: bytes / (reading / .seconds(1)))
    }
}
