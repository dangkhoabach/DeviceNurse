import DeviceNurseCore

/// What somebody is asked to do in each test.
extension Wording {
    static func task(_ id: CheckID) -> Headline {
        switch id {
        case .screenSpots: Headline(title: words("Look for a dot that is wrong"), advice: words("On each color, look for a dot that stays dark or bright, and for lines. Wipe the screen first: dust looks the same."))
        case .screenEvenness: Headline(title: words("Look for shadows and stains"), advice: words("The gray should be the same everywhere. Look for darker corners, colored patches, and shapes that stay from an earlier picture."))
        case .screenSmoothness: Headline(title: words("Watch the bar cross the screen"), advice: words("The Mac counts how many pictures a second its screen shows. The bar should move without jumps."))
        case .screenBrightnessKeys: Headline(title: words("Press the brightness keys"), advice: words("Make the screen darker, then brighter. The Mac watches the value; you look whether the screen follows without a flicker."))
        case .keys: Headline(title: words("Press every key once"), advice: words("A key goes out as soon as it answers. Use the mouse or the trackpad for the buttons below: here all keys belong to the test."))
        case .keyboardBacklight: Headline(title: words("Do all keys glow?"), advice: words("macOS lights the keys only where it is dark: cover the notch, or turn them up in Control Center › Keyboard Brightness. All keys should be equally bright."))
        case .trackpad: Headline(title: words("Move one finger over the whole trackpad"), advice: words("Begin with the pointer inside this field. Go up to every edge, then press, scroll, pinch and rotate."))
        case .touchID: Headline(title: words("Touch the sensor"), advice: words("It is the key at the top right. The owner of a stored fingerprint has to do it; macOS tells this app only yes or no."))
        case .speakers: Headline(title: words("Listen to each side"), advice: words("Each sound should come from its own side, and be clear from the lowest to the highest tone: no rattle, no buzz, no gap."))
        case .microphone: Headline(title: words("Speak, then listen to yourself"), advice: words("The Mac records three seconds and plays them back."))
        case .soundMeasurement: Headline(title: words("Let the Mac listen to itself"), advice: words("It plays tones on the left, then on the right, and records them. Keep the room quiet and the speakers free."))
        case .headphones: Headline(title: words("Plug in headphones"), advice: words("Use a pair with a cable. Then listen to each side, and turn the plug a little: the sound must not crackle."))
        case .camera: Headline(title: words("Look into the camera"), advice: words("The picture should be sharp and clean, without spots and without a colored tint. No picture is kept."))
        case .ports: Headline(title: words("Plug something into every port"), advice: words("A charger or a USB disk will do. Leave it in for two seconds, then take the next port. The plug should sit firmly."))
        case .lidMovement: Headline(title: words("Move the lid"), advice: words("Open it wide and bring it halfway back. It should move evenly and stay where you leave it. Do not close it: the Mac would go to sleep."))
        case .lightChange: Headline(title: words("Cover the light sensor"), advice: words("It sits beside the camera. The number has to fall while your finger is on it."))
        case .partsAndService: Headline(title: words("Look up which parts were replaced"), advice: words("Macs with Apple silicon keep a list of repairs, which only System Settings can show."))
        case .bodyCase: Headline(title: words("Look at the case from all sides"), advice: words("Look for dents at the corners and for cracks. Put the Mac on a flat table: it must not rock, and the bottom must not bulge."))
        case .bodyHinge: Headline(title: words("Try the hinge"), advice: words("Lift the lid with one finger, then tip the Mac gently. The lid should move evenly, without a creak, and stay where it is."))
        case .bodyScrews: Headline(title: words("Look at the screws at the bottom"), advice: words("Every screw should be there, sit flat and have a clean head."))
        case .bodyCoating: Headline(title: words("Look along the dark screen"), advice: words("Let light fall on it from the side. Spots and stains that do not wipe off mean that the coating is worn."))
        case .bodyStory: Headline(title: words("Ask about water and repairs"), advice: words("Ask whether anything was ever spilled on this Mac, and what was repaired, by whom. Let them show you the receipt."))
        default: Headline(title: name(id), advice: meaning(id))
        }
    }

    /// How long a test takes somebody who does it for the first time.
    static func seconds(_ id: CheckID) -> Int {
        switch id {
        case .keys, .ports: 80
        case .trackpad: 40
        case .screenSpots, .screenEvenness, .partsAndService, .bodyStory: 25
        case .speakers, .headphones, .camera: 20
        default: 12
        }
    }

    /// "4 things to try, about 2 minutes".
    static func effort(_ ids: [CheckID]) -> String {
        words("\(ids.count) things to try") + ", " + words("about \(minutes(ids)) minutes")
    }

    static func minutes(_ ids: [CheckID]) -> Int { max(1, Int((Double(ids.reduce(0) { $0 + seconds($1) }) / 60).rounded())) }

    static func name(_ finding: SoundCheck.Finding) -> String {
        switch finding {
        case .fine: words("Both sides are there")
        case .leftSilent: words("The left side is silent")
        case .rightSilent: words("The right side is silent")
        case .leftIncomplete: words("Tones are missing on the left")
        case .rightIncomplete: words("Tones are missing on the right")
        case .microphoneSilent: words("The microphone hears nothing")
        case .unclear: words("Too quiet to tell. Turn the sound up.")
        }
    }
}
