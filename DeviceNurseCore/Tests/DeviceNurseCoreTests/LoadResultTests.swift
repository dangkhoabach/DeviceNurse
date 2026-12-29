@testable import DeviceNurseCore
import Testing

struct LoadResultTests {
    /// `seconds` of work: the processor at 100, at `slowed` after 30 seconds and at 60 beside the graphics.
    private func samples(_ seconds: Int, slowed: Double = 100) -> [LoadSample] {
        (1...seconds).map { second in
            let isAlone = second <= seconds / 2
            return LoadSample(seconds: Double(second), processor: isAlone ? (second > 30 ? slowed : 100) : 60, graphics: isAlone ? nil : 500,
                              vitals: Vitals(celsius: 50 + Double(second) / 10, rpm: Double(second), heat: second > 100 ? .fair : .nominal))
        }
    }

    private func reading(_ id: CheckID, _ result: LoadResult) -> Reading? { (result.processorLines + result.graphicsLines).first { $0.id == id }?.reading }

    /// What the graphics take away from the processor is not a loss of speed.
    @Test func theProcessorIsHeldAgainstItselfAlone() {
        #expect(LoadResult(samples: samples(600), ending: .finished, hasGraphics: true).processorKept == 100)
        let slow = LoadResult(samples: samples(600, slowed: 70), ending: .finished, hasGraphics: true)
        #expect(abs(slow.processorKept! - 70) < 0.001 && slow.graphicsKept == 100)
    }

    @Test func aFinishedRunIsGood() {
        let result = LoadResult(samples: samples(120), ending: .finished, hasGraphics: true)
        #expect(reading(.loadProcessor, result) == .flag(true) && reading(.loadGraphics, result) == .flag(true))
        #expect(reading(.loadMinutes, result) == .number(2) && reading(.loadHottest, result) == .number(62) && reading(.loadFanSpeed, result) == .number(120))
        #expect(reading(.loadHeat, result) == .text("fair") && reading(.loadEnding, result) == .text("finished"))
    }

    /// A run that was cut short never counts as good, and has no speed to compare.
    @Test(arguments: [LoadEnding.stopped, .tooHot, .batteryLow, .switchedOff])
    func whatWasCutShortSaysNothing(ending: LoadEnding) {
        let result = LoadResult(samples: Array(samples(600).prefix(30)), ending: ending, hasGraphics: true)
        #expect(reading(.loadProcessor, result) == .unreadable(.stoppedEarly) && reading(.loadGraphics, result) == .unreadable(.stoppedEarly))
        #expect(reading(.loadProcessorKept, result) == nil && reading(.loadGraphicsKept, result) == nil)
        let expected: Verdict? = switch ending { case .switchedOff: .problem; case .tooHot: .worthALook; default: nil }
        #expect(Rules(purpose: .buying).judge(Line(.loadEnding, .text(ending.rawValue)), among: []).verdict == expected)
    }

    @Test func aMacWithoutGraphicsIsNotCalledGoodForThem() {
        let result = LoadResult(samples: samples(120).map { LoadSample(seconds: $0.seconds, processor: 100, vitals: $0.vitals) }, ending: .finished, hasGraphics: false)
        #expect(reading(.loadGraphics, result) == .unreadable(.missing) && result.processorKept == 100)
    }

    @Test func theBatteryIsKeptForItsOwner() {
        #expect(Vitals(charge: 9, isPluggedIn: false).objection == .batteryLow)
        #expect(Vitals(charge: 9, isPluggedIn: true).objection == nil && Vitals(charge: 10, isPluggedIn: false).objection == nil)
        #expect(Vitals(heat: .critical).objection == .tooHot && Vitals(heat: .serious).objection == nil)
    }
}
