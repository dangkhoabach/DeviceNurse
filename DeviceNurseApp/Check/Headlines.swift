import DeviceNurseCore

/// The first thing a page says: the answer, and what to do about it.
struct Headline: Equatable {
    var title: String
    var advice: String
}

extension Wording {
    /// The whole Mac in one sentence.
    static func headline(_ board: Board, isReading: Bool) -> String {
        if isReading, board.verdict(.locks) != .problem { return words("Reading this Mac…") }
        if board.reading(.virtualMachine)?.flag == true { return words("This is not a real Mac") }
        let problems = board.count(.problem), looks = board.count(.worthALook)
        return switch (board.purpose, problems, looks) {
        case (.buying, 1, _): words("One problem to solve before you pay")
        case (.buying, 2..., _): words("\(problems) problems to solve before you pay")
        case (.owning, 1, _): words("One problem to look into")
        case (.owning, 2..., _): words("\(problems) problems to look into")
        case (.buying, _, _) where isUnsure(board): words("Still unknown: whether this Mac is locked, or belongs to somebody else")
        case (_, _, 1): words("No problem found, one thing is worth a look")
        case (_, _, 2...): words("No problem found, \(looks) things are worth a look")
        default: words("Everything that was read is good")
        }
    }

    /// Nobody can say yet whether the Mac is locked or managed. Nothing else counts for more to a buyer.
    private static func isUnsure(_ board: Board) -> Bool {
        [CheckID.activationLock, .mdmEnrollment].contains { board.judgement($0)?.verdict == .untested }
    }

    static func headline(_ group: CheckGroup, _ board: Board) -> Headline {
        switch group {
        case .locks: locks(board)
        case .identity: identity(board)
        case .battery: battery(board)
        case .storage: drive(board)
        case .screen, .keyboard, .sound, .body: byHand(group, board)
        case .connections: connections(board)
        case .sensors: sensors(board)
        case .incidents: incidents(board)
        case .load: load(board)
        }
    }

    private static func locks(_ board: Board) -> Headline {
        let isBuying = board.purpose == .buying
        func isProblem(_ ids: CheckID...) -> Bool { ids.contains { board.judgement($0)?.verdict == .problem } }
        if isProblem(.activationLock) {
            return Headline(title: words("This Mac is still locked to someone"),
                            advice: words("Activation Lock is on. Ask the seller to switch off Find My before you pay: without that, nobody can set this Mac up again."))
        }
        if isProblem(.mdmEnrollment, .automatedEnrollment, .managedProfiles) {
            return Headline(title: words("This Mac belongs to an organization"),
                            advice: words("Erasing it does not help: it is managed again as soon as it is set up. Only the organization can release it."))
        }
        if isProblem(.blockedAppleServers) {
            return Headline(title: words("This Mac is kept from asking who it belongs to"),
                            advice: isBuying ? words("Somebody blocked the servers of Apple that know it. Do not pay before you have seen how to be sure.")
                                : words("Somebody blocked the servers of Apple that know it. Find out who did it, and why."))
        }
        if [CheckID.mdmEnrollment, .automatedEnrollment, .managedProfiles].contains(where: { board.judgement($0)?.verdict == .worthALook }) {
            return Headline(title: words("An organization manages this Mac"),
                            advice: words("On a Mac from work or school that is normal. If you bought it for yourself, ask where it came from."))
        }
        switch board.verdict(.locks) {
        case .worthALook where !(isBuying && isUnsure(board)):
            let names = (board.groups[.locks] ?? []).filter { board.judgement($0.id)?.verdict == .worthALook }.map { name($0.id) }.joined(separator: ", ")
            return isBuying ? Headline(title: words("No lock, but there are questions"), advice: words("Ask the seller about: \(names)."))
                : Headline(title: words("Something here is worth a look"), advice: words("Look at: \(names)."))
        case .worthALook, .untested:
            return Headline(title: words("Not all of the locks could be read"), advice: words("Read again. A line that stays empty is neither a good sign nor a bad one."))
        default: break
        }
        if isBuying {
            return Headline(title: words("No lock was found"), advice: words("Nothing on this Mac says that it belongs to somebody else. Only Apple’s servers know for certain: see how to be sure."))
        }
        return board.reading(.activationLock)?.flag == true
            ? Headline(title: words("Protected, and managed by nobody else"), advice: words("Activation Lock is on, so a thief can’t use this Mac. macOS does not tell apps whose account it is: check that it is yours."))
            : Headline(title: words("Managed by nobody else"), advice: words("Activation Lock is off, so a thief could erase this Mac and use it. Switching on Find My switches it on too."))
    }

    private static func identity(_ board: Board) -> Headline {
        if board.reading(.virtualMachine)?.flag == true {
            return Headline(title: words("This is not a real Mac"), advice: words("macOS runs inside an app here. Nothing on these pages says anything about the computer under it."))
        }
        return Headline(title: board.reading(.modelName)?.text ?? words("What this Mac is"),
                        advice: board.purpose == .buying ? words("Compare these lines with what the seller wrote, with the box and with the bottom of the Mac.")
                            : words("What a buyer or a repair shop will ask you."))
    }

    private static func battery(_ board: Board) -> Headline {
        let held = board.reading(.batteryCapacity)?.number.map(percent), cycles = board.reading(.batteryCycles)?.number.map(count)
        switch board.verdict(.battery) {
        case .notApplicable: return Headline(title: words("This Mac has no battery"), advice: words("It runs on power from the wall."))
        case .worthALook:
            guard let held, let cycles else { break }
            return Headline(title: words("This battery is worn"), advice: board.purpose == .owning ? words("It holds \(held) of what it held when it was new. Charge cycles so far: \(cycles). A new battery gives the lost hours back.")
                : words("It holds \(held) of what it held when it was new. Charge cycles so far: \(cycles). Plan for a new one, and count it in the price."))
        case .good:
            guard let held, let cycles else { break }
            return Headline(title: words("This battery is in good shape"), advice: words("It holds \(held) of what it held when it was new. Charge cycles so far: \(cycles)."))
        default: break
        }
        return Headline(title: words("The battery could not be read completely"), advice: words("The lines below say what is missing, and why."))
    }

    private static func drive(_ board: Board) -> Headline {
        switch board.verdict(.storage) {
        case .problem: Headline(title: words("This drive is failing"), advice: words("Save what is on it now. In most Macs the drive is part of the main board and costs a lot to replace."))
        case .worthALook: Headline(title: words("This drive needs a closer look"), advice: words("It still works. The lines below say what stands out."))
        case .good: Headline(title: words("This drive is in good shape"), advice: words("It passed its own test and reports no errors."))
        case .notApplicable: Headline(title: words("A virtual drive"), advice: words("It keeps no record of its health."))
        case .untested, nil: Headline(title: words("The drive could not be read completely"), advice: words("The lines below say what is missing, and why."))
        }
    }

    /// Parts that only a person can judge.
    private static func byHand(_ group: CheckGroup, _ board: Board) -> Headline {
        let lines = (board.groups[group] ?? []).filter { Rules.isJudged($0.id) }
        func names(_ verdict: Verdict) -> String { lines.filter { board.judgement($0.id)?.verdict == verdict }.map { name($0.id) }.joined(separator: ", ") }
        switch board.verdict(group) {
        case .problem:
            return Headline(title: words("Something here is faulty"),
                            advice: board.purpose == .buying ? words("Not in order: \(names(.problem)). Ask what a repair costs before you agree on a price.") : words("Not in order: \(names(.problem))."))
        case .worthALook: return Headline(title: words("Something here is worth a look"), advice: words("Look at: \(names(.worthALook))."))
        case .good: return Headline(title: words("Everything here works"), advice: words("Every test was done, and none found a fault."))
        case .notApplicable: return Headline(title: words("Nothing to try here"), advice: words("This Mac has no such parts of its own."))
        case .untested, nil:
            // Before the first test and in the middle of them are two different things to say.
            return lines.contains { if case .value = $0.reading { true } else { false } }
                ? Headline(title: words("Good so far, but not finished"), advice: words("Still unknown: \(names(.untested))."))
                : Headline(title: words("Nobody has tried this yet"), advice: words("A Mac can’t judge these parts alone. Every test takes less than two minutes, and you can skip any of them."))
        }
    }

    private static func connections(_ board: Board) -> Headline {
        let radios = [CheckID.wifi, .bluetooth].compactMap { board.reading($0)?.flag }
        return switch board.verdict(.connections) {
        case .problem where board.reading(.ports)?.flag == false: Headline(title: words("A port does not work"), advice: words("A port on the main board is costly to repair. Try another cable first, to be sure."))
        case .problem: Headline(title: words("A radio does not answer"), advice: words("Every Mac has Wi-Fi and Bluetooth. One that is not found is a fault of the Mac."))
        case .good: Headline(title: words("Everything here answers"), advice: words("Wi-Fi, Bluetooth and the ports work."))
        case .untested where radios == [true, true]: Headline(title: words("Wi-Fi and Bluetooth answer"), advice: words("The ports have to be tried by hand, with a cable in each of them."))
        default: Headline(title: words("Not everything could be tried"), advice: words("Switch on Wi-Fi and Bluetooth, then read again."))
        }
    }

    private static func sensors(_ board: Board) -> Headline {
        switch board.verdict(.sensors) {
        case .problem where board.reading(.liquidInPort)?.flag != true: byHand(.sensors, board)
        case .problem: Headline(title: words("There is liquid in a port"), advice: words("Unplug everything and let the Mac dry. On a Mac for sale it is a reason to stop."))
        default: (board.reading(.temperatureSensors)?.number ?? 0) > 0
            ? Headline(title: words("The sensors answer"), advice: words("The numbers are from the moment of reading. Read again to see them change."))
            : Headline(title: words("No sensor answers"), advice: words("On a real Mac that is unusual. Read again."))
        }
    }

    /// The parts of a page and the lines in each.
    static func sections(_ group: CheckGroup) -> [(title: String, ids: [CheckID])] {
        let all = CheckID.allCases.filter { $0.group == group }
        switch group {
        case .locks:
            let protection: [CheckID] = [.systemIntegrity, .secureBoot, .signedSystemVolume, .fileVault], people: [CheckID] = [.userAccounts, .screenTimeProfiles]
            return [(words("Who still has a say over this Mac"), all.filter { !protection.contains($0) && !people.contains($0) }),
                    (words("Protections of macOS"), protection), (words("Good to know"), people)]
        case .identity:
            return [(words("What this Mac is"), all)]
        case .load:
            let measured = all.filter { !Rules.isJudged($0) }
            return [(words("What counts"), all.filter { !measured.contains($0) }), (words("What was measured"), measured)]
        case .battery, .storage, .screen, .keyboard, .sound, .connections, .sensors, .body, .incidents:
            // What was noted during a test stands right under it.
            let counts = all.filter { Rules.isJudged($0) || $0.isNotedByTest }
            return [(words("What counts"), counts), (words("Good to know"), all.filter { !counts.contains($0) })].filter { !$0.1.isEmpty }
        }
    }
}
