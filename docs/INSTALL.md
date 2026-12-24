# Install Larchcast

Larchcast is a free, open-source macOS launcher for Apple silicon Macs, distributed outside the Mac
App Store. There is no App Store target, no StoreKit, no in-app purchase and no payment code.

## Requirements

- An Apple silicon Mac (arm64) running macOS 26 or later.
- For source builds: Xcode 27, [XcodeGen](https://github.com/yonaskolb/XcodeGen), and for lint
  `swiftlint` (`brew install swiftlint`). Node is needed only for generated data and some local checks.
- Network access is not required to run the app. Weather, AI providers, MCP servers, Raycast
  extensions and update checks reach the network only when you enable or use them.

## Install from a release

Version 0.1.0 is published on the fork's GitHub Releases page. The stable cask is available from
the fork's own tap; Homebrew 6 and later require trusting the non-official tap before loading the
cask:

```sh
# Stable
brew tap larchcast/larchcast
brew trust larchcast/larchcast
brew install --cask larchcast

# Beta, once the first beta cask is published
brew install --cask larchcast@beta
```

Direct downloads (signed and notarized DMG, updater ZIP, signature and AGPL source archive) are
published on the fork's GitHub Releases page:
<https://github.com/larchcast/larchcast/releases>.

The `larchcast@beta` cask will be added with the first published beta release. Beta and stable
share the same app identity and data, so installing a beta replaces stable rather than running side
by side. Casks declare `auto_updates true`: the app updates itself from its own GitHub release feed,
and Homebrew does not fight or roll back that update. The local Debug build shares the `app.larchcast`
identity and data but carries `LarchcastReleaseChannel=development`, so it never updates itself.

## Build from source

You can also build the fork locally from source.

```sh
git clone https://github.com/larchcast/larchcast.git
cd larchcast
brew install xcodegen
./Scripts/setup-signing.sh
./Scripts/check-branding.sh
xcodegen generate
xcodebuild -project Larchcast.xcodeproj -scheme Larchcast -configuration Debug \
  -derivedDataPath build/DerivedData build
```

The Debug build produces `Larchcast Dev.app` with the shared `app.larchcast` bundle id, so it uses
the same preferences, caches and login item as an installed release; `just run` quits running
instances first. Keychain service names match, but a differently signed build may need approval or
be denied access; macOS permissions follow the signing identity, so grant them to the build you run.
Fresh clones build with ad-hoc signing; `./Scripts/setup-signing.sh` selects the stable
`Larchcast Self-Signed` identity so macOS keeps permissions across rebuilds of that same identity.
Open
`Larchcast.xcodeproj` and press ⌘R if you prefer the IDE.

## First launch

- macOS asks for each permission (Accessibility, Input Monitoring, Screen Recording, Microphone,
  Camera, Contacts, Calendars, Reminders, Full Disk Access, Automation) only when a feature needs
  it. Grant it once for Larchcast; permissions cannot be copied from Tinycast or another launcher
  because they belong to the bundle id.
- Keychain items (AI keys, MCP secrets, OAuth tokens) must be entered once in Larchcast for the
  same reason.
- The login item is registered again for Larchcast.
- Existing Tinycast, Raycast, Alfred and Pipcast data is only read. On first launch Larchcast offers
  to bring it over; you can repeat this from **Settings → Import → Re-run migration**, import a
  Raycast export under **Settings → Import** and built Raycast extensions under **Settings →
  Extensions**. See [`docs/MIGRATION.md`](MIGRATION.md).

## Update and uninstall

- Releases update from the fork's own GitHub Releases feed (`larchcast/larchcast`), checking
  about every 12 hours and installing at quit or relaunch. Settings → General can turn the automatic
  check off; manual checks stay available.
- Uninstall an app and its leftovers from the launcher with ⌘K → **Uninstall Application**; the
  feature moves files to the Trash. To remove Larchcast itself, move the app to the Trash and remove
  the paths listed in [`PRIVACY.md`](../PRIVACY.md#your-choices-and-deletion). Original Tinycast,
  Raycast, Alfred and Pipcast data is never touched.

## Troubleshooting

- **Build tool errors:** check `xcode-select -p` and prefix with
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` when the Command Line Tools are selected.
- **Signing:** see [`docs/signing.md`](signing.md). Releases are signed with a Developer ID and
  notarized; local builds are not notarized.
- **Updates fail closed:** release downloads must have a valid update signature or match the
  running copy's Developer ID requirement, and the development channel never updates. That is
  expected, not a bug.
- More help: [`SUPPORT.md`](../SUPPORT.md).
