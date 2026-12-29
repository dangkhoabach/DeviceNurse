import Foundation
import Metal

/// The same idea for the graphics: whole numbers mixed over and over, once as integers and once as
/// floats that stay exact. The processor has worked out the answers in its own way.
///
/// Compiled while running: a library built beforehand needs a part of Xcode that has to be downloaded.
final class GraphicsWork: @unchecked Sendable {
    static let seeds = 4_096, turns = 4_096

    static let source = """
    #include <metal_stdlib>
    kernel void mix(device uint *answers [[buffer(0)]], uint place [[thread_position_in_grid]]) {
        uint seed = place % \(seeds);
        uint whole = seed * 2654435761u + 1u;
        float real = float(seed);
        for (uint turn = 0; turn < \(turns); turn++) {
            whole ^= whole << 13; whole ^= whole >> 17; whole ^= whole << 5;
            real = real * 3.0f + 1.0f;
            real -= 4096.0f * metal::floor(real / 4096.0f);
        }
        answers[place] = whole ^ uint(real);
    }
    """

    static let answers: [UInt32] = (0..<UInt32(seeds)).map { seed in
        var whole = seed &* 2_654_435_761 &+ 1, real = seed
        for _ in 0..<turns {
            whole ^= whole << 13; whole ^= whole >> 17; whole ^= whole << 5
            real = (real * 3 + 1) % 4_096
        }
        return whole ^ real
    }

    /// Two workers, so that the next piece already waits while the last one is looked over.
    static let workers = 2
    /// The screen needs the graphics too: no piece of work holds them much longer than this.
    private static let pieceSeconds = 0.008
    private static let largestPiece = 1_048_576

    private let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLComputePipelineState

    init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let mix = try? device.makeLibrary(source: Self.source, options: nil).makeFunction(name: "mix"),
              let pipeline = try? device.makeComputePipelineState(function: mix) else { return nil }
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
    }

    func worker() -> Workload.Round {
        var size = Self.seeds * 4
        let buffer = device.makeBuffer(length: Self.largestPiece * 4, options: .storageModeShared)
        return { [self] in
            guard let buffer else { return .stopped }
            return autoreleasepool {
                // Answers left from the last piece would pass for new ones.
                memset(buffer.contents(), 0, size * 4)
                guard let commands = queue.makeCommandBuffer(), let encoder = commands.makeComputeCommandEncoder() else { return .stopped }
                encoder.setComputePipelineState(pipeline)
                encoder.setBuffer(buffer, offset: 0, index: 0)
                encoder.dispatchThreads(MTLSize(width: size, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: pipeline.maxTotalThreadsPerThreadgroup, height: 1, depth: 1))
                encoder.endEncoding()
                commands.commit()
                commands.waitUntilCompleted()
                guard commands.status == .completed else { return .stopped }
                let isRight = stride(from: 0, to: size, by: Self.seeds).allSatisfy { memcmp(buffer.contents() + $0 * 4, Self.answers, Self.seeds * 4) == 0 }
                guard isRight else { return .wrong }
                let done = size / Self.seeds
                if commands.gpuEndTime - commands.gpuStartTime < Self.pieceSeconds / 2, size < Self.largestPiece { size *= 2 }
                return .done(done)
            }
        }
    }
}
