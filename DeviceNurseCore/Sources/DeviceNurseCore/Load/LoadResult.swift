/// What a run of hard work says about the Mac.
///
/// First the processor works alone, then the graphics join in. They share heat and power, so the
/// processor is only held against itself while it was alone.
public struct LoadResult: Sendable, Equatable {
    public let samples: [LoadSample]
    public let ending: LoadEnding
    /// Whether the graphics could be given any work at all.
    public let hasGraphics: Bool

    public init(samples: [LoadSample], ending: LoadEnding, hasGraphics: Bool) {
        self.samples = samples
        self.ending = ending
        self.hasGraphics = hasGraphics
    }

    /// The first seconds everything is held against, and the last ones that are.
    public static let opening = 20
    static let closing = 60

    /// How much of its first speed was left at the end, in percent. `nil` when there was too little time to tell.
    static func kept(_ work: [Double]) -> Double? {
        guard work.count >= 2 * opening else { return nil }
        let first = work.prefix(opening).reduce(0, +) / Double(opening)
        let last = work.dropFirst(opening).suffix(closing)
        return first > 0 ? last.reduce(0, +) / Double(last.count) / first * 100 : nil
    }

    public var processorKept: Double? { Self.kept(samples.filter { $0.graphics == nil }.map(\.processor)) }
    public var graphicsKept: Double? { Self.kept(samples.compactMap(\.graphics)) }

    /// Under the check of the processor: that one, how it ended, and what was measured.
    public var processorLines: [Line] {
        let vitals = samples.map(\.vitals)
        var lines = [Line(.loadProcessor, answer(fault: .processorFault)), Line(.loadEnding, .text(ending.rawValue))]
        if let last = samples.last { lines.append(Line(.loadMinutes, .number(last.seconds / 60))) }
        if let kept = processorKept { lines.append(Line(.loadProcessorKept, .number(kept))) }
        if let hottest = vitals.compactMap(\.celsius).max() { lines.append(Line(.loadHottest, .number(hottest))) }
        if let fastest = vitals.compactMap(\.rpm).max() { lines.append(Line(.loadFanSpeed, .number(fastest))) }
        if let worst = vitals.map(\.heat).max() { lines.append(Line(.loadHeat, .text(worst.rawValue))) }
        return lines
    }

    public var graphicsLines: [Line] {
        [Line(.loadGraphics, hasGraphics ? answer(fault: .graphicsFault) : .unreadable(.missing))] + (graphicsKept.map { [Line(.loadGraphicsKept, .number($0))] } ?? [])
    }

    /// Only a run that went to its end says "no mistake". One that was cut short says nothing.
    private func answer(fault: LoadEnding) -> Reading {
        switch ending {
        case fault: .flag(false)
        case .finished: .flag(true)
        default: .unreadable(.stoppedEarly)
        }
    }
}
