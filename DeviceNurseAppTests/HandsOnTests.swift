import AppKit
import DeviceNurseCore
import Testing
@testable import DeviceNurse

@MainActor
@Suite(.serialized) struct HandsOnTests {
    /// The answers of a walk, in the order they were given.
    private final class Kept { var lines: [[Line]] = [] }

    private func walk(_ tests: [CheckID]) -> (HandsOn, Kept) {
        let kept = Kept(), walk = HandsOn { lines, _ in kept.lines.append(lines) }
        walk.start(tests)
        return (walk, kept)
    }

    @Test func goodHasToWaitUntilTheMacHasSeenEnough() {
        let (walk, kept) = walk([.trackpad, .camera])
        walk.answer(.good)
        #expect(walk.current == .trackpad && kept.lines.isEmpty)
        walk.report(.trackpad, isReady: true, notes: [Line(.trackpadArea, .number(97))])
        walk.answer(.good)
        #expect(kept.lines == [[Line(.trackpad, .flag(true), source: .person), Line(.trackpadArea, .number(97))]])
        // What one test has seen says nothing about the next.
        #expect(walk.current == .camera && !walk.isReady)
        // A sound that ends late belongs to the test it was played in.
        walk.report(.trackpad, isReady: true, notes: [Line(.trackpadArea, .number(97))])
        walk.answer(.good)
        #expect(walk.current == .camera && kept.lines.count == 1)
        walk.answer(.problem)
        #expect(kept.lines.last == [Line(.camera, .flag(false), source: .person)])
        #expect(walk.current == nil)
    }

    @Test func whatIsSkippedIsNeverGood() {
        let (walk, kept) = walk([.camera, .touchID, .speakers, .keys])
        walk.hinder(.camera, .unreadable(.notAllowed))
        walk.answer(.skipped)
        walk.hinder(.camera, .unreadable(.notAllowed))
        walk.hinder(.touchID, .notApplicable)
        walk.answer(.skipped)
        walk.report(.speakers, isReady: true, notes: [Line(.soundMeasured, .text("fine"))])
        walk.answer(.skipped)
        #expect(kept.lines == [[Line(.camera, .unreadable(.notAllowed), source: .person)], [Line(.touchID, .notApplicable, source: .person)], [Line(.speakers, .unreadable(.skipped), source: .person)]])
        walk.stop()
        #expect(walk.current == nil && kept.lines.count == 3)

        let groups: [CheckGroup: [Line]] = [.sound: [Line(.speakers, .unreadable(.notTried)), Line(.camera, .unreadable(.notTried))]]
        let board = Board(Checkup.merge(groups, [.camera: kept.lines[0], .speakers: [Line(.speakers, .flag(true), source: .person)]]), purpose: .buying)
        #expect(board.marks(.sound) == [.good, .untested])
        #expect(board.verdict(.sound) == .untested)
        #expect(board.toTry.isEmpty)
    }

    /// Every key of the built-in keyboard, as macOS would send it.
    @Test func theKeyboardFieldSeesEveryKey() throws {
        let view = KeyboardNSView(KeyLog(KeyboardMap(.ansi)))
        let modifiers: [Int: UInt] = [59: 0x1, 56: 0x2, 60: 0x4, 55: 0x8, 54: 0x10, 58: 0x20, 61: 0x40, 63: NSEvent.ModifierFlags.function.rawValue, 57: NSEvent.ModifierFlags.capsLock.rawValue]
        func event(_ type: NSEvent.EventType, _ code: Int, _ flags: UInt = 0, at time: Double) throws -> NSEvent {
            try #require(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: flags), timestamp: time, windowNumber: 0, context: nil,
                                          characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: UInt16(code)))
        }
        for (index, code) in view.log.map.needed.sorted().enumerated() {
            let time = Double(index)
            if let bit = modifiers[code] {
                view.flagsChanged(with: try event(.flagsChanged, code, bit, at: time))
                view.flagsChanged(with: try event(.flagsChanged, code, at: time + 0.1))
            } else {
                view.keyDown(with: try event(.keyDown, code, at: time))
                view.keyUp(with: try event(.keyUp, code, at: time + 0.1))
            }
        }
        #expect(view.log.missing.isEmpty)
        #expect(view.log.faulty.isEmpty && view.log.down.isEmpty)
    }

    /// The five plain pictures are exactly the colors they claim to be: a tint would hide a dead dot.
    @Test func thePicturesArePure() throws {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        for (picture, expected) in zip(ScreenPicture.spots, [[255, 255, 255], [0, 0, 0], [255, 0, 0], [0, 255, 0], [0, 0, 255]] as [[UInt8]]) {
            let context = try #require(CGContext(data: nil, width: 32, height: 20, bitsPerComponent: 8, bytesPerRow: 128, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            picture.draw(in: CGRect(x: 0, y: 0, width: 32, height: 20), context)
            let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
            for pixel in 0..<640 { #expect((0..<3).map { pixels[pixel * 4 + $0] } == expected) }
        }
    }
}
