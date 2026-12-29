import DeviceNurseCore
import Foundation

extension Wording {
    static func symbol(_ kind: Incident.Kind) -> String {
        switch kind {
        case .panic: "exclamationmark.triangle.fill"
        case .restart: "arrow.clockwise"
        case .crash: "xmark.app"
        case .hang: "hourglass"
        }
    }

    static func sentence(_ incident: Incident) -> String {
        let app = incident.app ?? words("An app")
        return switch incident.kind {
        case .panic: words("The whole Mac stopped (kernel panic)")
        case .restart: words("The Mac restarted by itself")
        case .crash: words("\(app) quit unexpectedly")
        case .hang: words("\(app) stopped answering")
        }
    }

    /// What a report says about the Mac. It never names a broken part: no report proves one.
    static func explanation(_ cause: IncidentDetails.Cause?) -> String {
        switch cause {
        case .hardware: words("A part of the Mac itself reported an error. Once can be chance. If it comes back, have the Mac checked: with Apple Diagnostics first, then by a repair shop.")
        case .stoppedAnswering: words("macOS no longer answered, and the Mac started again to get out of it. Software can do that, and so can a failing part. What counts is whether it comes back.")
        case .kernelExtension(let name): words("Software from somebody other than Apple was at work in the core of macOS: \(name). Update or remove it, and see whether it happens again.")
        case .unknown: words("The report does not say whether software or a part of the Mac was the reason. What counts is whether it comes back.")
        case .app: words("This is about the app, not about the Mac. Look for an update of the app.")
        case nil: words("The report could not be read. macOS may have thrown it away in the meantime.")
        }
    }

    static func incidents(_ board: Board) -> Headline {
        let panics = Int(board.reading(.panics)?.number ?? 0), days = Int(Threshold.incidentDays.value), reach = board.line(.incidentReach)
        switch board.verdict(.incidents) {
        case .problem:
            return Headline(title: words("This Mac keeps breaking down"),
                            advice: board.purpose == .buying ? words("It stopped completely \(panics) times in \(days) days. Do not pay before somebody has found out why.")
                                : words("It stopped completely \(panics) times in \(days) days. Make a backup, then run Apple Diagnostics or ask a repair shop."))
        case .worthALook where panics > 0:
            return Headline(title: words("The whole Mac stopped not long ago"), advice: words("That can come from an update or a driver, and from a failing part. Open the incident below to see what is known."))
        case .worthALook:
            return Headline(title: words("This Mac restarted by itself"), advice: words("Nobody shut it down before. Open the incident below to see what is known."))
        case .good:
            guard let reach, let known = reach.reading.number, known < Threshold.incidentDays.value else { return Headline(title: words("No serious incident in \(days) days"), advice: words("The Mac did not stop completely, and did not restart by itself.")) }
            return Headline(title: words("No serious incident was found"), advice: words("But the reports of macOS reach back only this far: \(value(reach)). After an erase or a cleanup that says little."))
        case .untested, .notApplicable, nil:
            return Headline(title: words("The history could not be read"), advice: words("Only an administrator may read the reports about the whole Mac. What happened to it is unknown, not nothing."))
        }
    }

    static func time(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: AppLocale.selected.locale))
    }
}
