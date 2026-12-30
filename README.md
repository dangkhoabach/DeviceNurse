# DeviceNurse

A native macOS app (Swift, SwiftUI) that checks a Mac: before you buy a used one, or because you want to
know how your own is doing. It reads what the Mac knows about itself, walks you through what only a
person can see, hear or press, and says in plain words what is good, what is worth a look and what is a
problem. It runs from a USB disk without being installed, and sends nothing anywhere.

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/overview-dark.webp"><img src="docs/screenshots/overview-light.webp" alt="The overview of a used Mac: one problem to solve before paying, with the parts of the Mac below it"></picture>

## What it does

- **Locks first.** Activation Lock, management by a company or a school, traces of an earlier enrollment,
  profiles, a `hosts` file that keeps the Mac from asking Apple, FileVault, startup security. These decide
  whether the Mac will be yours at all.
- **What it really is.** Model and year, chip, cores, memory, drive, part number and region of sale, to
  compare with the advertisement and with the number on the case.
- **Battery and drive.** Capacity and charge cycles against what Apple designed for; the drive's own
  health log with wear, errors, hours of work and how often the power was cut.
- **Quick Check.** Ten minutes with a Mac somebody wants to sell, step by step, with a clock.
- **17 tests for your eyes, ears and hands.** Dead pixels and an uneven screen, every key, the trackpad and
  Touch ID, speakers, microphone, camera, each port, the lid, the light sensor. Where the Mac can notice by
  itself, *Good* can only be pressed once it has.
- **Hard work.** Two or ten minutes for processor and graphics, in which every answer is checked, with the
  speed that is left, temperature and fans second by second. And 1 GB written to the drive and read back.
- **Incidents.** Kernel panics, restarts by themselves, crashed and frozen apps, day by day, each with what
  it says about the Mac and what it doesn't.
- **A report.** PDF, Markdown or a few lines for a message, in either language, with the serial number
  hidden unless you ask for it. An installed copy keeps earlier checks and compares them.
- **Without the app.** A script for the Terminal reads the most telling lines when the app can't be opened.

Every line says where it was read, and the limit it was judged by. There is no score: one locked Mac with
a perfect battery is still a locked Mac. What could not be read, and what nobody tried, is called *Unknown*,
never *Good*.

It runs in English and Vietnamese, light and dark.

<table>
  <tr>
    <td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/quick-dark.webp"><img src="docs/screenshots/quick-light.webp" alt="Quick Check: the Mac works hard while you look at the case"></picture></td>
    <td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/locks-dark.webp"><img src="docs/screenshots/locks-light.webp" alt="The locks of a Mac, with an explanation of one of them"></picture></td>
  </tr>
  <tr>
    <td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/load-dark.webp"><img src="docs/screenshots/load-light.webp" alt="Hard work: speed, temperature and fans over two minutes"></picture></td>
    <td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/incidents-dark.webp"><img src="docs/screenshots/incidents-light.webp" alt="Incidents, day by day"></picture></td>
  </tr>
  <tr>
    <td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/keys-dark.webp"><img src="docs/screenshots/keys-light.webp" alt="The test of the keys"></picture></td>
    <td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/report-dark.webp"><img src="docs/screenshots/report-light.webp" alt="The report before it is saved"></picture></td>
  </tr>
</table>

The Mac in the pictures was made up.

## Requirements

macOS 14 Sonoma or later, Apple silicon or Intel.

| | Tried |
|---|---|
| MacBook Pro 14-inch with M3 Pro, macOS 27.3 | Yes, developed on it |
| A new macOS 27.3.1 in a virtual machine, with an administrator and with a standard account | Yes |
| macOS 14, 15 and 26 | Not yet |
| Intel | It is built for Intel, but has not run on one yet |
| A Mac that is really locked or managed | Not yet; the rules are tested with invented data |

If you try it on something that is missing here, please
[say how it went](https://github.com/dangkhoabach/DeviceNurse/issues). Leave out serial numbers.

## Install

Download the latest version from
[apps.dangkhoabach.vn/devicenurse](https://apps.dangkhoabach.vn/devicenurse) or from
[Releases](https://github.com/dangkhoabach/DeviceNurse/releases), and drag DeviceNurse to Applications.

The app is signed with an Apple Development certificate, not a Developer ID, and is not notarized, so
macOS blocks the first launch. Open it once, press **Done**, then go to
**System Settings → Privacy & Security → Open Anyway**. Read the buttons: the one that stands out may be
*Move to Trash*. macOS asks for the name and the password of an administrator.

Updates arrive through **Check for Updates…**, signed with the release key.

### On a Mac that isn't yours

A seller may not want to type a password for you. What decides is not the USB disk but the mark that
macOS puts on what a browser has downloaded; it stays on the app when you copy it. Tried on macOS 27.3.1:

| Way | Password of an administrator |
|---|---|
| The script `devicenurse.sh`, started from the Terminal, also from a USB disk | Not needed |
| The script, pasted as one line | Not needed |
| The app on a USB disk, without the mark | Not needed |
| The app from a downloaded disk image, or copied from there to a USB disk | Needed |

**The script** is the way that always worked. Open Terminal, type `bash` and a space, drag `devicenurse.sh`
into the window and press Return. It is a file of its own on the
[Releases](https://github.com/dangkhoabach/DeviceNurse/releases) page: put it on a USB disk before you go. On a
standard account macOS may ask whether Terminal may read the disk.

<details>
<summary><strong>With a network and no USB disk: one line</strong></summary>

```bash
curl -fsSL https://raw.githubusercontent.com/dangkhoabach/DeviceNurse/main/scripts/devicenurse.sh | bash
```

This runs whatever is at that address without your having seen it. If you would rather look first, open the
[script](scripts/devicenurse.sh): it is one file, calls only tools of macOS, and has no `sudo` in it.

</details>

<details>
<summary><strong>A USB disk from which the app opens at once</strong></summary>

Prepare it at home, on your own Mac. A file fetched with `curl` doesn't get the mark, so macOS doesn't stop
the app on the other Mac. It also means that macOS no longer asks you about it: compare the checksums with
the ones on the Releases page first.

```bash
cd /Volumes/USB        # the name of your disk
curl -fLO https://github.com/dangkhoabach/DeviceNurse/releases/download/v1.0.1/DeviceNurse-1.0.1-AppleSilicon.dmg
curl -fLO https://github.com/dangkhoabach/DeviceNurse/releases/download/v1.0.1/devicenurse.sh
shasum -a 256 DeviceNurse-1.0.1-AppleSilicon.dmg devicenurse.sh
```

Open the disk image and copy DeviceNurse to the disk, next to the script. For Intel Macs take the file that ends
in `Intel` as well, and keep the two apps in folders of their own.

Do this only with a disk of your own and files whose checksums are right. Never switch off Gatekeeper, on
anybody's Mac.

</details>

Before the Mac is handed over, delete the copy if you made one, and under **System Settings → Privacy &
Security** take back the camera and the microphone if you tested them.

### When the Mac shows *Hello*

Nothing can be opened then, by anyone. Choose **When the Mac still says Hello** in the app at home and print the
page: it says how to see the locks during setup and how to start Apple Diagnostics.

## Privacy

**Nothing leaves this Mac.** No account, no telemetry, no analytics. The exceptions, all of them:

- An installed copy asks `updates.dangkhoabach.vn` for updates, if you say yes when it offers to on its second
  start, or when you choose **Check for Updates…**. Settings can turn it off again.
- Links open Apple's pages, or this one, in your browser when you click them.
- A report goes where you save or share it.

It changes nothing on the Mac, never asks for a password, and needs neither Full Disk Access nor an
administrator. Camera and microphone are used only while their tests are open, and nothing is recorded.

**What stays behind.** Outside of the Applications folder, DeviceNurse keeps nothing: no settings, no
checks. macOS itself makes an empty folder with the app's name for the graphics in its folder for temporary
files, and an empty settings file (42 bytes) once you have saved a report. It also remembers whether the app
may use the camera and the microphone. An installed copy keeps your settings and, in
`~/Library/Application Support/DeviceNurse`, your earlier checks without the full serial number.

A report shows the last four characters of the serial number, and no names of people, Macs or networks. If
you have it list every incident, the names of apps are in it.

## What it can't know

- **Whether the Mac was reported stolen.** Only Apple and the police know. *Activation Lock: Off* doesn't say
  that it wasn't.
- **Whether a company still owns it**, for certain. Only Apple's servers know, and a Mac asks them when it is
  set up with a network after being erased. No sign of it is shown as just that, not as *Good*.
  **How to Be Sure…** in the app lists the ways to find out.
- **Replaced parts.** macOS lists them only on some Macs and tells no app; you are shown where to look.
- **Water, falls, bent cases, opened screws.** You are asked to look, and your answer is marked as yours.
- **What was deleted.** Whoever erases a Mac erases its incidents too. The app says how far back the reports
  go; on the Mac it was developed on that is one week.
- **Incidents on a standard account.** macOS lets only administrators read the reports, and then they are
  *Unknown*.
- **Tomorrow.** Every number is one look at one moment. The report is a note, not a certificate.

## Limits

| | Worth a look | Problem |
|---|---|---|
| Activation Lock, or management by an organization, for a buyer | | On |
| Battery capacity | Below 80%, or macOS recommends service | |
| Charge cycles | As many as the battery was designed for (1,000 unless it says otherwise) | |
| Wear of the drive | From 80% of its life | From 100%, or any error in what it holds |
| Kernel panics in 30 days | One | Three |
| Restarts by themselves in 30 days | One | |
| Hard work | Stopped by heat or by the graphics | A wrong answer, or the Mac switched itself off |

80% and the design cycles are [Apple's](https://support.apple.com/102888), and 100% wear is what the maker
of the drive expects of it. The other numbers are this app's own choice; they are all in
[`Threshold.swift`](DeviceNurseCore/Sources/DeviceNurseCore/Rules/Threshold.swift).

## Speed

Measured on the MacBook Pro above with a release build, while other programs were at work.

| | |
|---|---|
| Until the window is there | 0.5 s; 0.9 s the very first time |
| All that is read by itself | 0.4 s |
| Reading 1,000 incident reports | Under 0.1 s |
| The script | 0.6 s |
| At rest | 55 MB of memory, 0.0% of the processor, no connection |
| Size | 5.8 MB; the download is 3.3 MB |

Not measured yet: the test of the camera, and the app while every core is at work.

## How it works

- **`DeviceNurseCore`** (Swift package) has three parts. The core holds the lines, limits, verdicts and
  reports, without touching the Mac, and is tested on both sides of every limit. The readers only read:
  IOKit, the sensors, the health log of the drive, `system_profiler` once for everything, and the incident
  reports. The third part does the hard work.
- **`DeviceNurseApp`** (SwiftUI): the window, the tests, the report as a PDF with real text.
- **`scripts/devicenurse.sh`** (bash 3.2, as macOS has it): the same names, words and verdicts for 18 lines. A
  test compares its limits with the app's.
- Some numbers come from parts of macOS that Apple doesn't document: temperatures, fans, the angle of the lid,
  light. If one is missing on another version, its line says so and the rest goes on.

## Build from source

Requirements: Xcode 26 or later.

```zsh
cp Local.xcconfig.example Local.xcconfig   # then pick a signing identity in it
open DeviceNurse.xcodeproj
```

Tests:

```zsh
swift test --package-path DeviceNurseCore
xcodebuild test -project DeviceNurse.xcodeproj -scheme DeviceNurseApp -destination 'platform=macOS'
```

`swift run --package-path DeviceNurseCore readings` prints every line that is read on your Mac. A debug build
can show an invented Mac, for a look or a screenshot:
`DeviceNurse -sample used -page battery -language en -look dark`.

Releases are built, verified and packaged locally: see [docs/release.md](docs/release.md).

## Forking

Change these before you ship your own build, so it doesn't share data or updates with the official app:

- `PRODUCT_BUNDLE_IDENTIFIER` in the Xcode project.
- `SUFeedURL` and `SUPublicEDKey` in `DeviceNurseApp/Info.plist`, with your own Sparkle key.

## Security

Please report vulnerabilities privately, as described in [SECURITY.md](SECURITY.md).

## Contributing

Issues are welcome, and so is word from a Mac this has never run on. This is a personal project, so pull
requests are read but may not be merged.

## License

[MIT](LICENSE) for the source code. The DeviceNurse name and app icon are not covered by the license; use
your own for a fork.

DeviceNurse contains Sparkle (MIT); its notices are in
[`ThirdPartyNotices.txt`](DeviceNurseApp/Resources/ThirdPartyNotices.txt) and in the app under Settings. Mac,
macOS and Touch ID are trademarks of Apple Inc., which has nothing to do with this app.
