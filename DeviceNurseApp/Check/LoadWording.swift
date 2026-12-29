import DeviceNurseCore

/// What is said about a Mac that was put to work.
extension Wording {
    static func name(_ ending: LoadEnding) -> String {
        switch ending {
        case .finished: words("Worked to the end")
        case .stopped: words("Stopped by hand")
        case .tooHot: words("Stopped: too hot")
        case .batteryLow: words("Stopped: battery nearly empty")
        case .processorFault, .graphicsFault: words("Stopped at a wrong answer")
        case .graphicsStopped: words("The graphics stopped working")
        case .switchedOff: words("The Mac went off")
        }
    }

    static func name(_ heat: HeatLevel) -> String {
        switch heat {
        case .nominal: words("Not at all")
        case .fair: words("A little")
        case .serious: words("Hot, so it slowed down")
        case .critical: words("Too hot")
        }
    }

    /// Right after a run, above its graphs.
    static func sentence(_ ending: LoadEnding) -> (text: String, verdict: Verdict) {
        switch ending {
        case .finished: (words("It worked to the end without a mistake."), .good)
        case .stopped: (words("You stopped it. No mistake until then."), .untested)
        case .tooHot: (words("It got too hot, so the test ended."), .worthALook)
        case .batteryLow: (words("The battery is nearly empty. Plug in the charger and start again."), .untested)
        case .processorFault: (words("The processor gave a wrong answer."), .problem)
        case .graphicsFault: (words("The graphics gave a wrong answer."), .problem)
        case .graphicsStopped: (words("The graphics stopped working. No wrong answer until then."), .worthALook)
        case .switchedOff: (words("The Mac went off."), .problem)
        }
    }

    /// Instead of the answer, as long as there is none.
    static var working: Headline { Headline(title: words("This Mac is hard at work"), advice: words("The answer comes at the end. You can look at other pages in the meantime.")) }

    static func load(_ board: Board) -> Headline {
        let isBuying = board.purpose == .buying
        func isProblem(_ id: CheckID) -> Bool { board.judgement(id)?.verdict == .problem }
        if isProblem(.loadProcessor) || isProblem(.loadGraphics) {
            return Headline(title: words("This Mac makes mistakes under load"),
                            advice: isBuying ? words("Something inside is faulty: the chip, the memory or their power. Do not buy it.")
                                : words("Something inside is faulty: the chip, the memory or their power. Save what matters to you, and have it looked at."))
        }
        if isProblem(.loadEnding) {
            return Headline(title: words("This Mac goes off under load"), advice: words("A worn battery, the power or the main board can be the reason. A repair shop has to find out which."))
        }
        if isProblem(.loadDrive) {
            return Headline(title: words("The drive gives back something else"), advice: words("What was written did not come back the same. Save what is on this drive now."))
        }
        if board.reading(.loadEnding)?.text == LoadEnding.graphicsStopped.rawValue {
            return Headline(title: words("The graphics stopped working under load"), advice: words("That can be chance. Start the Mac again, close other apps and run the test once more. If it happens again, have the Mac looked at."))
        }
        if board.verdict(.load) == .worthALook {
            return Headline(title: words("This Mac gets too hot under load"), advice: words("Its fans or its vents can be blocked. Let it cool down, put it on a table with free air around it, and try once more."))
        }
        guard board.reading(.loadProcessor)?.flag == true, let minutes = board.line(.loadMinutes) else {
            return Headline(title: words("Nobody has put this Mac to work yet"), advice: words("Some faults only show when a Mac is hot and busy: wrong answers, a Mac that goes off, fans that stand still."))
        }
        let kept = board.reading(.loadProcessorKept)?.number.map { " " + words("At the end the processor still had \(percent($0.rounded(.down))) of its first speed.") }
        let open = [CheckID.loadGraphics, .loadDrive].filter { board.judgement($0)?.verdict == .untested }.map { name($0) }.joined(separator: ", ")
        return Headline(title: words("No mistake under load"),
                        advice: words("Worked hard for: \(value(minutes)).") + (kept ?? "") + (open.isEmpty ? "" : " " + words("Still unknown: \(open).")))
    }

    static func reasonText(_ obstacle: LoadTest.DriveObstacle) -> String {
        switch obstacle {
        case .noRoom: words("The drive is too full. This test needs 5 GB of free space.")
        case .notAllowed: words("macOS did not let the app write its file.")
        }
    }
}
