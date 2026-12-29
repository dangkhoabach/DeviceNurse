import Accelerate
import CryptoKit
import DeviceNurseCore
import Foundation

/// Work with one right answer: a digest that is written down below, and products of whole numbers
/// that are small enough to be exact. They keep different parts of a core busy.
enum ProcessorWork {
    static let block: [UInt64] = {
        var noise = Noise(seed: 1)
        return (0..<131_072).map { _ in noise.next().littleEndian }
    }()
    static let digest: [UInt8] = [
        0x85, 0xb6, 0x6b, 0x3a, 0x58, 0x16, 0xd6, 0x86, 0xde, 0xb4, 0x2f, 0x2d, 0x24, 0x73, 0xd9, 0xa7,
        0x12, 0x1c, 0xeb, 0x75, 0xc8, 0x22, 0xb8, 0x38, 0xf9, 0x58, 0xc7, 0x6c, 0xa8, 0x6e, 0xd8, 0xea,
    ]

    static let side = 128
    static let products = 16
    static let factors: (left: [Float], right: [Float]) = {
        var noise = Noise(seed: 2)
        func matrix() -> [Float] { (0..<side * side).map { _ in Float(noise.next() % 16) } }
        return (matrix(), matrix())
    }()
    /// Worked out one number at a time in whole numbers, by other parts of the core than the ones on trial.
    static let product: [Float] = {
        let left = factors.left.map { Int($0) }, right = factors.right.map { Int($0) }
        return (0..<side * side).map { place in
            Float((0..<side).reduce(0) { $0 + left[place / side * side + $1] * right[$1 * side + place % side] })
        }
    }()

    static func worker() -> Workload.Round {
        let (left, right) = factors, expected = product
        var found = [Float](repeating: 0, count: expected.count)
        return {
            guard block.withUnsafeBytes({ SHA256.hash(data: $0).elementsEqual(digest) }) else { return .wrong }
            for _ in 0..<products {
                vDSP_mmul(left, 1, right, 1, &found, 1, vDSP_Length(side), vDSP_Length(side), vDSP_Length(side))
                guard memcmp(found, expected, expected.count * MemoryLayout<Float>.stride) == 0 else { return .wrong }
            }
            return .done(1)
        }
    }
}
