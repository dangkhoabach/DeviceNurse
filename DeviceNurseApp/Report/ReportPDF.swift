import AppKit
import CoreText
import DeviceNurseCore

/// Writes a report on A4 pages: the first says how the Mac is, the others hold every line.
/// Drawn directly, so the text can be searched and copied, and away from the main thread.
struct ReportPDF {
    static let page = CGRect(x: 0, y: 0, width: 595.276, height: 841.89)

    static func data(_ report: Report) -> Data {
        var writer = ReportPDF(report: report)
        writer.layOut()
        return writer.write()
    }

    private enum Ink {
        static let text = color(0x1F191D), secondary = color(0x494047), muted = color(0x685F65), line = color(0xE0D9DE), tint = color(0xFAF1F7), accent = color(0xA01675)

        static func color(_ hex: UInt32) -> CGColor {
            CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }

        static func verdict(_ verdict: Verdict) -> CGColor {
            switch verdict {
            case .good: color(0x15803D)
            case .worthALook: color(0xA8500A)
            case .problem: color(0xC52A2A)
            case .untested, .notApplicable: muted
            }
        }
    }

    private struct Style {
        var size: CGFloat
        var weight = NSFont.Weight.regular
        var color = Ink.text
    }

    /// A piece of text with the room it takes.
    private struct Block {
        let setter: CTFramesetter
        let size: CGSize
    }

    private typealias Drawing = (CGContext) -> Void

    private let report: Report
    private var pages: [[Drawing]] = [[]]
    /// How far down the page is filled.
    private var y = margin
    private var hasTableHead = false
    /// The part whose table is being written: a page that begins in the middle of it says so.
    private var openPart: String?

    private static let margin: CGFloat = 44, bottom = page.height - 62, width = page.width - 2 * margin
    /// Where the columns of the tables begin, and how wide they are.
    private static let columns: [(x: CGFloat, width: CGFloat)] = [(22, 160), (192, 122), (324, 128), (462, width - 462)]

    private init(report: Report) { self.report = report }

    // MARK: - What goes where

    private mutating func layOut() {
        put(report.title, Style(size: 22, weight: .bold), gap: 5)
        for fact in report.facts { put(fact, Style(size: 10.5, color: Ink.secondary), gap: 2) }
        put(report.checked, Style(size: 10.5, color: Ink.muted), gap: 16)
        putResult()
        if !report.attention.isEmpty {
            heading(report.labels.attention)
            for row in report.attention { putAttention(row) }
            y += 12
        }
        heading(report.labels.parts)
        for part in report.parts { putPart(part) }
        y += 14
        let note = block(report.labels.disclaimer, Style(size: 9, color: Ink.muted), Self.width)
        room(for: note.size.height)
        draw(note, x: 0, y: y)

        newPage()
        put(report.labels.details, Style(size: 15, weight: .bold), gap: 10)
        hasTableHead = true
        putTableHead()
        for part in report.parts where !part.rows.isEmpty { putTable(part) }
    }

    private mutating func putResult() {
        let result = block(report.result, Style(size: 15, weight: .bold), Self.width - 28), top = y, height = result.size.height + 44
        add { context in
            context.setFillColor(Ink.tint)
            context.addPath(CGPath(roundedRect: Self.flip(CGRect(x: Self.margin, y: top, width: Self.width, height: height)), cornerWidth: 9, cornerHeight: 9, transform: nil))
            context.fillPath()
        }
        draw(result, x: 14, y: top + 12)
        var x: CGFloat = 14
        for count in report.counts {
            let text = block("\(count.number) \(count.name)", Style(size: 10, weight: .medium, color: Ink.secondary), 200)
            seal(count.verdict, x: x, y: top + result.size.height + 19, size: 12)
            draw(text, x: x + 17, y: top + result.size.height + 25 - text.size.height / 2)
            x += 17 + text.size.width + 18
        }
        y += height + 18
    }

    private mutating func putAttention(_ row: Report.Row) {
        let name = block(row.name, Style(size: 10.5, weight: .semibold), 190), value = block(row.value, Style(size: 10.5, weight: .semibold, color: Ink.verdict(row.verdict ?? .untested)), 110)
        let limit = block(row.limit ?? row.note ?? "", Style(size: 9, color: Ink.muted), Self.width - 346)
        let height = max(name.size.height, value.size.height, limit.size.height) + 8
        room(for: height)
        if let verdict = row.verdict { seal(verdict, x: 0, y: y, size: 13) }
        draw(name, x: 22, y: y); draw(value, x: 224, y: y); draw(limit, x: 346, y: y + 1)
        y += height
    }

    /// A part in one line: what it is, the answer, and a mark for every check, as in the window.
    private mutating func putPart(_ part: Report.Part) {
        let marks = CGFloat(part.marks.count) * 5.5
        let name = block(part.name, Style(size: 10.5, weight: .semibold), 116), answer = block(part.answer, Style(size: 10.5, color: Ink.secondary), Self.width - 146 - marks - 12)
        let height = max(name.size.height, answer.size.height, 15) + 11
        room(for: height)
        rule(at: y)
        let top = y + 6
        if let verdict = part.verdict { seal(verdict, x: 0, y: top, size: 13) }
        draw(name, x: 22, y: top); draw(answer, x: 146, y: top)
        for (index, mark) in part.marks.enumerated() {
            let tall: CGFloat = mark == .problem ? 14 : mark == .worthALook ? 10 : 6
            let bar = CGRect(x: Self.margin + Self.width - marks + CGFloat(index) * 5.5 + 2, y: top + 14 - tall, width: 3.5, height: tall)
            add { context in
                context.addPath(CGPath(roundedRect: Self.flip(mark == .untested ? bar.insetBy(dx: 0.35, dy: 0.35) : bar), cornerWidth: 1.4, cornerHeight: 1.4, transform: nil))
                context.setFillColor(Ink.verdict(mark)); context.setStrokeColor(Ink.muted); context.setLineWidth(0.7)
                context.drawPath(using: mark == .untested ? .stroke : .fill)
            }
        }
        y += height
    }

    private mutating func putTableHead() {
        let labels = [report.labels.check, report.labels.found, report.labels.limit, report.labels.source]
        for (label, column) in zip(labels, Self.columns) { draw(block(label, Style(size: 8, weight: .semibold, color: Ink.muted), column.width), x: column.x, y: y) }
        y += 16
        guard let openPart else { return }
        let title = block(openPart, Style(size: 10, weight: .bold, color: Ink.secondary), Self.width - 22)
        draw(title, x: 22, y: y)
        y += title.size.height + 5
    }

    private mutating func putTable(_ part: Report.Part) {
        let title = block("\(part.name): \(part.answer)", Style(size: 11.5, weight: .bold), Self.width - 22)
        // A title at the foot of a page, away from its lines, would help nobody.
        room(for: title.size.height + 40)
        y += 5
        if let verdict = part.verdict { seal(verdict, x: 0, y: y, size: 14) }
        draw(title, x: 22, y: y)
        y += title.size.height + 6
        openPart = part.name
        defer { openPart = nil }
        for row in part.rows {
            let isMissing = row.verdict == .untested || row.verdict == .notApplicable
            let name = block(row.name, Style(size: 9.5, weight: .medium), Self.columns[0].width)
            let note = row.note.map { block($0, Style(size: 8, color: Ink.muted), Self.columns[0].width) }
            let value = block(row.value, Style(size: 9.5, weight: .semibold, color: isMissing ? Ink.muted : Ink.text), Self.columns[1].width)
            let limit = block(row.limit ?? "", Style(size: 8, color: Ink.muted), Self.columns[2].width), source = block(row.source, Style(size: 8, color: Ink.muted), Self.columns[3].width)
            let height = max(name.size.height + (note?.size.height ?? 0), value.size.height, limit.size.height, source.size.height) + 8
            room(for: height)
            rule(at: y)
            let top = y + 4
            if let verdict = row.verdict { seal(verdict, x: 1, y: top, size: 11) }
            draw(name, x: Self.columns[0].x, y: top)
            if let note { draw(note, x: Self.columns[0].x, y: top + name.size.height) }
            draw(value, x: Self.columns[1].x, y: top); draw(limit, x: Self.columns[2].x, y: top + 1); draw(source, x: Self.columns[3].x, y: top + 1)
            y += height
        }
        y += 10
    }

    // MARK: - Pieces

    private mutating func add(_ drawing: @escaping Drawing) { pages[pages.count - 1].append(drawing) }

    private mutating func newPage() {
        pages.append([])
        y = Self.margin
        if hasTableHead { putTableHead() }
    }

    private mutating func room(for height: CGFloat) { if y + height > Self.bottom { newPage() } }

    private mutating func put(_ text: String, _ style: Style, gap: CGFloat) {
        let block = block(text, style, Self.width)
        room(for: block.size.height)
        draw(block, x: 0, y: y)
        y += block.size.height + gap
    }

    private mutating func heading(_ text: String) {
        room(for: 50)
        put(text, Style(size: 12.5, weight: .bold), gap: 7)
    }

    private mutating func rule(at y: CGFloat) {
        add { context in
            context.setFillColor(Ink.line)
            context.fill(Self.flip(CGRect(x: Self.margin, y: y - 0.3, width: Self.width, height: 0.6)))
        }
    }

    private func block(_ text: String, _ style: Style, _ width: CGFloat) -> Block {
        // "USB-C 3" is one name: without this it breaks after its hyphen.
        let text = text.replacing("USB-C ", with: "USB-\u{2060}C\u{A0}")
        let setter = CTFramesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .init(kCTFontAttributeName as String): NSFont.systemFont(ofSize: style.size, weight: style.weight), .init(kCTForegroundColorAttributeName as String): style.color,
        ]))
        let size = CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(), nil, CGSize(width: width, height: 10_000), nil)
        return Block(setter: setter, size: CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up)))
    }

    /// `x` is counted from the margin, `y` from the top of the page.
    private mutating func draw(_ block: Block, x: CGFloat, y: CGFloat) {
        add { context in
            let frame = Self.flip(CGRect(x: Self.margin + x, y: y, width: block.size.width + 1, height: block.size.height + 1))
            CTFrameDraw(CTFramesetterCreateFrame(block.setter, CFRange(), CGPath(rect: frame, transform: nil), nil), context)
        }
    }

    /// The same seal as in the window, drawn here because its symbols are no text.
    private mutating func seal(_ verdict: Verdict, x: CGFloat, y: CGFloat, size: CGFloat) {
        add { context in
            let box = Self.flip(CGRect(x: Self.margin + x, y: y, width: size, height: size)), isHollow = verdict == .untested || verdict == .notApplicable
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: box.minX + x * size, y: box.maxY - y * size) }
            context.saveGState()
            context.setFillColor(Ink.verdict(verdict)); context.setStrokeColor(Ink.verdict(verdict)); context.setLineWidth(size * 0.075)
            if isHollow { context.strokeEllipse(in: box.insetBy(dx: size * 0.04, dy: size * 0.04)) } else { context.fillEllipse(in: box) }
            if !isHollow { context.setStrokeColor(.white) }
            context.setLineWidth(size * 0.115); context.setLineCap(.round); context.setLineJoin(.round)
            switch verdict {
            case .good: context.addLines(between: [point(0.29, 0.52), point(0.44, 0.67), point(0.71, 0.35)])
            case .worthALook: context.addLines(between: [point(0.5, 0.25), point(0.5, 0.56)]); context.addLines(between: [point(0.5, 0.75), point(0.5, 0.751)])
            case .problem: context.addLines(between: [point(0.34, 0.34), point(0.66, 0.66)]); context.addLines(between: [point(0.66, 0.34), point(0.34, 0.66)])
            case .untested:
                context.setLineWidth(size * 0.085)
                context.move(to: point(0.37, 0.39))
                context.addCurve(to: point(0.5, 0.58), control1: point(0.37, 0.18), control2: point(0.78, 0.27))
                context.addLines(between: [point(0.5, 0.74), point(0.5, 0.741)])
            case .notApplicable: context.addLines(between: [point(0.33, 0.5), point(0.67, 0.5)])
            }
            context.strokePath()
            context.restoreGState()
        }
    }

    private static func flip(_ rect: CGRect) -> CGRect { CGRect(x: rect.minX, y: page.height - rect.maxY, width: rect.width, height: rect.height) }

    // MARK: - Writing

    private mutating func write() -> Data {
        for index in pages.indices {
            let number = report.labels.page.replacing("##", with: "\(pages.count)").replacing("#", with: "\(index + 1)")
            let left = block(report.labels.madeWith, Style(size: 8, color: Ink.muted), 340), right = block(number, Style(size: 8, color: Ink.muted), 120), foot = Self.page.height - 40
            let current = pages.count
            pages.append([])
            rule(at: foot - 8); draw(left, x: 0, y: foot); draw(right, x: Self.width - right.size.width, y: foot)
            pages[index] += pages.remove(at: current)
        }
        let data = NSMutableData()
        var box = Self.page
        let about = [kCGPDFContextTitle: "DeviceNurse · \(report.title)", kCGPDFContextCreator: "DeviceNurse"] as CFDictionary
        guard let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: &box, about) else { return Data() }
        for drawings in pages {
            context.beginPDFPage(nil)
            for drawing in drawings { drawing(context) }
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }
}
