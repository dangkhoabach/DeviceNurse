# Releasing DeviceNurse

Everything runs locally on one Mac: no CI secrets. Build and sign here, upload by hand to
admin.dangkhoabach.vn, and Sparkle inside the installed app picks the new version up from
`updates.dangkhoabach.vn/devicenurse/appcast.xml`. A copy that runs from anywhere but the Applications
folder never asks for updates.

Builds are signed with an **Apple Development** certificate (a free Personal Team, Team ID
`83829K9Z69`), not Developer ID, and are not notarized. On another Mac the first launch needs
System Settings › Privacy & Security › **Open Anyway**.

macOS ties the permission for the camera and the microphone to the signature. With the same Team ID it
stays from one release to the next, so `release.sh` refuses any other certificate. An Apple
Development certificate is valid for one year. Before it expires, make a new one in Xcode ›
Settings › Accounts › the Personal Team › Manage Certificates › **+ Apple Development**, and put its
name in `Local.xcconfig`.

## One-time setup

1. **Signing** — `Local.xcconfig` (gitignored) with `CODE_SIGN_IDENTITY = Apple Development: …`
   and `DEVELOPMENT_TEAM = 83829K9Z69`; see `Local.xcconfig.example`.
2. **Sparkle EdDSA key pair** — made once, under the `devicenurse` Keychain account:
   ```bash
   .sparkle-tools/2.11.1/bin/generate_keys --account devicenurse
   ```
   Its public half goes into `DeviceNurseApp/Info.plist` as `SUPublicEDKey`. Without it the app has no
   updates and `release.sh` refuses to make a release. `--account` is required: without it the tools
   fall back to the default account and sign with another app's key. A new key pair means every
   installed copy rejects the next update. The first signature makes macOS ask whether `sign_update`
   may use the key: **Always Allow**.
3. **Tools** — `brew install create-dmg`. The Sparkle tools are fetched by `release.sh`; before the
   very first release, unpack the same archive by hand (its address and checksum are in the script).

## Cutting a release

```bash
./scripts/release.sh
```

It runs all tests, prompts for the version (Enter keeps the current one) and writes it, with today's
date, into `Info.plist`. Then: Release build (universal, temporary DerivedData) → checks of the
signatures, Hardened Runtime, Team ID, entitlements, architectures and coverage code → one copy per
chip (`ditto --arch`) → a DMG and a Sparkle signature for each. Output lands in
`release-output/<version>/` (gitignored): a `.dmg` and `.sig` per chip, `devicenurse.sh`, the symbols, and
the universal `.app` for `scripts/install-local.sh`.

Each DMG also holds the folder *If the App Does Not Open*, with the script for the Terminal and a note
in both languages.

The version must be `MAJOR.MINOR.PATCH` and not lower than the current one, since Sparkle never
offers a lower one. If anything fails after the version was written, `Info.plist` is restored.
Commit the version change afterwards and tag that commit.

`./scripts/release.sh --trial` makes the same build with the same checks for this Mac only,
without a new version, a DMG or a signature.

## Try by hand before a release

The tests can't press keys, listen or look. On a real laptop:

- Quick Check from start to end, with a watch: no more than ten minutes.
- Every key, the trackpad, Touch ID, both speakers and the microphone, the camera, one device in each
  port. Then the same with the permission for camera and microphone refused.
- The hard work for two minutes and for ten, and *Stop* in the middle; the speed of the drive.
- The app from a USB disk: it opens, says that nothing is kept, and leaves nothing behind but what the
  README names.
- The script in both languages, and that it agrees with the app.

## Build settings worth knowing

- `Local.xcconfig` is the base configuration of both build configurations, so the build fails
  until it exists rather than silently picking an identity.
- `ENABLE_HARDENED_RUNTIME` is `YES` for Release only: Debug builds link the app through a
  generated `<App>.debug.dylib`, and a test host hangs under Hardened Runtime.
- `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO` for Release: Xcode otherwise injects
  `get-task-allow` into Manual-signed builds.
- Entitlements: `app-sandbox` false, since the sandbox closes most of what is read here;
  `device.camera` and `device.audio-input`, which Hardened Runtime wants for the tests of the camera and
  the microphone; `cs.disable-library-validation`, so that a build signed ad-hoc can still load Sparkle.
- **Sparkle is pinned to an exact version**, and `Package.resolved` is committed. Bumping it also
  means updating `SPARKLE_VERSION` and `SPARKLE_SHA256` in `release.sh`.

## Uploading a release

Go to **admin.dangkhoabach.vn → Apps**, use "Publish new app" for the first release (slug
`devicenurse`) or "Republish" afterwards, tick macOS (Apple Silicon) and macOS (Intel), then upload:

| Platform | Installer file | Sparkle signature (.sig) |
|---|---|---|
| macOS (Apple Silicon) | `DeviceNurse-<version>-AppleSilicon.dmg` | `DeviceNurse-<version>-AppleSilicon.dmg.sig` |
| macOS (Intel) | `DeviceNurse-<version>-Intel.dmg` | `DeviceNurse-<version>-Intel.dmg.sig` |

Leave the Tauri-format "Updater bundle"/"Signature" fields empty. Compare the SHA-256 the script
printed with the uploaded file: the DMG and the signature are two separate fields, and a mismatch
makes every client reject the update.

## Tag and GitHub release

Tag the commit that set the version, never a later one, and publish a GitHub release from that tag:

```bash
git tag v<version> <commit>
git push origin v<version>
```

Title it `DeviceNurse <version>`, write the notes in English with an Install paragraph (**Open
Anyway** on first launch) and the SHA-256 of all three files, and attach the same two DMGs that went to
the admin panel and `devicenurse.sh`. The README names these files by hand: check that its commands still
fit. Check that the SHA-256 GitHub shows for each matches.

## Installing locally

```bash
./scripts/install-local.sh            # newest release-output/<version>
```

Quits the running copy, copies the `.app` into `/Applications` and launches it.
