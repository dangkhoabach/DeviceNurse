import DeviceNurseCore
import SwiftUI

/// Work, heat and fans under each other on one axis of time. Pointing at a moment shows its numbers in all three.
struct LoadGraphs: View {
    let samples: [LoadSample]
    let length: Double
    @State private var pointed: Double?

    private static let labels: CGFloat = 168, scale: CGFloat = 46

    var body: some View {
        let shown = pointed.flatMap { second in samples.min { abs($0.seconds - second) < abs($1.seconds - second) } }
        let sample = shown ?? samples[samples.count - 1]
        let work = samples.map { ($0.seconds, $0.processor / processorStart * 100) }, graphics = samples.compactMap { sample in sample.graphics.map { (sample.seconds, $0 / graphicsStart * 100) } }
        VStack(alignment: .leading, spacing: 18) {
            row(words("Work, compared with the start"), top: max(120, ((work + graphics).map(\.1).max() ?? 0).rounded(.up)), Wording.percent, [work, graphics], shown) {
                value(Wording.percent((sample.processor / processorStart * 100).rounded()), words("Processor"), isDashed: false)
                if let graphics = sample.graphics { value(Wording.percent((graphics / graphicsStart * 100).rounded()), words("Graphics"), isDashed: true) }
            }
            if samples.contains(where: { $0.vitals.celsius != nil }) {
                row(words("Hottest sensor"), top: 120, { Wording.celsius($0) }, [samples.compactMap { sample in sample.vitals.celsius.map { (sample.seconds, $0) } }], shown) {
                    value(sample.vitals.celsius.map(Wording.celsius) ?? "", nil, isDashed: false)
                }
            }
            if let fastest = samples.compactMap(\.vitals.rpm).max() {
                row(words("Fastest fan"), top: max(3_000, (fastest / 1_000).rounded(.up) * 1_000), Wording.count, [samples.compactMap { sample in sample.vitals.rpm.map { (sample.seconds, $0) } }], shown) {
                    value(sample.vitals.rpm.map(Wording.rpm) ?? "", nil, isDashed: false)
                }
            }
            HStack(spacing: 0) {
                Text(verbatim: shown.map { words("After \(Self.time($0.seconds))") } ?? "").foregroundStyle(Theme.text).frame(width: Self.labels, alignment: .leading)
                Text(verbatim: Self.time(0))
                Spacer()
                Text("\(Self.time(length / 2)), the graphics join in")
                Spacer()
                Text(verbatim: Self.time(length))
                Color.clear.frame(width: Self.scale, height: 1)
            }
            .padding(.top, -6)
            .font(.system(size: 11)).monospacedDigit().foregroundStyle(Theme.muted).lineLimit(1)
        }
    }

    /// What 100% is: the first seconds, or as many of them as there are.
    private var processorStart: Double { Self.start(samples.lazy.map(\.processor).prefix(LoadResult.opening)) }
    private var graphicsStart: Double { Self.start(samples.lazy.compactMap(\.graphics).prefix(LoadResult.opening)) }
    private static func start(_ work: some Collection<Double>) -> Double { max(1, work.reduce(0, +) / Double(max(1, work.count))) }

    private static func time(_ seconds: Double) -> String { Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)) }

    private func row(_ title: String, top: Double, _ label: @escaping (Double) -> String, _ lines: [[(Double, Double)]], _ shown: LoadSample?, @ViewBuilder values: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: title).font(.system(size: 12.5)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                values()
            }
            .frame(width: Self.labels - 12, alignment: .leading).padding(.trailing, 12)
            .accessibilityElement(children: .combine)
            plot(top, lines, shown)
            VStack(alignment: .leading) {
                Text(verbatim: label(top)).offset(y: -5)
                Spacer(minLength: 0)
                Text(verbatim: label(0)).offset(y: 5)
            }
            .font(.system(size: 10.5)).monospacedDigit().foregroundStyle(Theme.muted).lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .padding(.leading, 6).frame(width: Self.scale, alignment: .leading).accessibilityHidden(true)
        }
        .frame(height: 88)
    }

    private func plot(_ top: Double, _ lines: [[(Double, Double)]], _ shown: LoadSample?) -> some View {
        GeometryReader { space in
            let size = space.size
            let place = { (second: Double, value: Double) in CGPoint(x: min(1, second / length) * size.width, y: (1 - min(1, max(0, value / top))) * size.height) }
            Path { path in for share in [0, 0.5, 1] { path.move(to: CGPoint(x: 0, y: size.height * share)); path.addLine(to: CGPoint(x: size.width, y: size.height * share)) } }
                .stroke(Theme.line, lineWidth: 1)
            Path { path in path.move(to: CGPoint(x: size.width / 2, y: 0)); path.addLine(to: CGPoint(x: size.width / 2, y: size.height)) }
                .stroke(Theme.strongLine, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
            ForEach(lines.indices, id: \.self) { index in
                Path { path in path.addLines(lines[index].map(place)) }
                    .stroke(index == 0 ? Theme.accentText : Theme.secondaryText, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: index == 0 ? [] : [5, 4]))
            }
            if let shown {
                let x = place(shown.seconds, 0).x
                Path { path in path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)) }.stroke(Theme.muted, lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .overlay { GeometryReader { space in
            Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                if case .active(let point) = phase { pointed = point.x / space.size.width * length } else { pointed = nil }
            }
        } }
        .accessibilityHidden(true)
    }

    private func value(_ text: String, _ name: String?, isDashed: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(verbatim: text).font(.system(size: name == nil ? 22 : 17, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.text)
            if let name {
                Path { path in path.move(to: CGPoint(x: 0, y: 4)); path.addLine(to: CGPoint(x: 16, y: 4)) }
                    .stroke(isDashed ? Theme.secondaryText : Theme.accentText, style: StrokeStyle(lineWidth: 2, dash: isDashed ? [4, 3] : [])).frame(width: 16, height: 8).accessibilityHidden(true)
                Text(verbatim: name).font(.system(size: 12)).foregroundStyle(Theme.muted)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }
}
