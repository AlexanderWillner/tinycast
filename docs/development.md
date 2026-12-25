# Development

The local loop: set up, build, run, regenerate. Shipping a build is [release.md](release.md);
verifying a change is [testing.md](testing.md).

## Requirements

- An Apple silicon Mac running macOS 26 or later.
- Xcode 27: it provides the SwiftUI macro plugin and the SDK.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen), [just](https://github.com/casey/just), and for
  linting `swiftlint`: `brew install xcodegen just swiftlint`.
- Node, for the generators and the local stub servers some test suites start. It is the only
  scripting runtime here; building the app still needs none of it.

## First-time setup

Fresh clones build with ad-hoc signing. Run `./Scripts/setup-signing.sh` once to create and select the
`Larchcast Self-Signed` code-signing identity; builds sign with it, which is what keeps macOS from
forgetting the Accessibility grant on every rebuild. Details in **[signing.md](signing.md) §1**.

CloudSync is disabled in the fork and builds carry no iCloud entitlements or provisioning profile,
so the self-signed identity above is the only setup needed. See [signing.md](signing.md#icloud-sync).

That is the whole required setup. Editor configuration is personal and the repo does not prescribe it;
the section below is a note for anyone who wants it, not a step.

## Build & run

```sh
just build
just run
```

`just build` regenerates `Larchcast.xcodeproj` from `project.yml` and builds the Debug app into
`build/DerivedData`; the XcodeGen post-generation step pins the root package folder reference to
`LarchcastWorkspace`, so regenerating from any worktree leaves `Larchcast.xcodeproj` unchanged.
`just run` builds and opens `Larchcast Dev.app`. `just --list` shows the full set, including
`just test`, `just e2e`, `just lint`, `just check` and `just format`.

Or open `Larchcast.xcodeproj` and press ⌘R. The equivalent manual build is:

```sh
xcodebuild -project Larchcast.xcodeproj -scheme Larchcast -configuration Debug \
    -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/DerivedData build
```

`xcodebuild` uses whatever `xcode-select` points at; if that's the Command Line Tools rather than
Xcode, prefix with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (the SwiftUI
`@State`/`@FocusState` macros need Xcode's macOS platform).

The native Xcode project owns the app bundle, entitlements, signing and helper embedding.
[Package.swift](../Package.swift) gives SwiftPM the app sources as a library for indexing and tests.
Launch the app through Xcode or VS Code's F5 so it has a bundle identity. Xcode uses the package's
`FileIndexing`, `DictationCore` and `ProcessIO` libraries and the two packages under `Packages/`.
Both Xcode and SwiftPM discover files in their target folders automatically. Add new app sources in
`Larchcast/`, helper code in `Helpers/<target>/` and shared library code in `Sources/<module>/`.

The app target builds and embeds `ClipboardTextHelper` under `Contents/Helpers`, signing it on copy.
Build the app scheme to include it; copying only the main executable omits OCR support. The helper's
executable name stays fixed even when release builds override the app's product name for a channel.

Dictation similarly embeds its Swift/Core ML helper, named `Larchcast Dev Dictation` in Debug and
`Larchcast Dictation` in Release, in an accessory `.app` bundle without a bundled icon. Model weights
download on demand; none are app resources.

### The dev build

Debug builds keep the product name **`Larchcast Dev.app`** and the `larchcast-dev://` link scheme, but
share the release bundle id `app.larchcast`. Every persisted thing is keyed by that id, so a Debug
run uses the same state as an installed copy: `~/Library/Preferences/app.larchcast.plist`,
`~/Library/Application Support/app.larchcast/`, `~/Library/Caches/app.larchcast/`,
`~/.config/larchcast/settings.json`; the same Keychain service names; the `SMAppService` login item;
and TCC decisions per signing identity. Only one of Debug and installed releases can run at a time;
`just run` quits running instances first (finish any active dictation before running it, since
quitting cancels an in-flight session). Debug sets `LarchcastReleaseChannel` to `development`,
which keeps it from checking for updates; EndToEnd keeps its own `app.larchcast.dev.e2e` identity
for UI tests. TCC grants follow the code signature's designated requirement, so Debug (ad-hoc or
`Larchcast Self-Signed`) does not inherit a release's permissions; grant them to the build you run.

The Debug build starts with whatever state the installed app has; its Accessibility grant and
hotkeys survive rebuilds while the bundle identity and `Larchcast Self-Signed` signing identity stay
the same. Keychain items use the same service names, but a differently signed build may require
approval or be denied access.

**What earns a place in Caches is refetchable, and nothing else.** Anything the user would notice the
loss of goes in Application Support: `~/Library/Caches` is excluded from Time Machine and the system
reclaims it under disk pressure without saying so.

Consequences worth knowing:

- Don't bind a global hotkey while another build is running; whichever registered first wins until
  it quits.
- The Hyper Key's Caps Lock remap lives on the keyboards, which are **shared, not per-bundle**:
  enable Hyper in one build at a time so their keyboard owners do not compete. An identical mapping
  already installed by another build is left unowned.

### Debugging Settings

Settings runs as a second instance of the app, started with `--role=settings` and linked to the main app
over its stdin and stdout, so it cannot be launched on its own. Open Settings, then attach Xcode's
debugger to that process (Debug › Attach to Process, the `Larchcast Dev` entry whose arguments name the
role). See [architecture.md](architecture.md#the-settings-process).

## Upstream sync

`just pick-upstream` fetches `upstream` (Tinycast), skips commits listed in
`Scripts/upstream-ignore.txt`, asks an AI to classify new commits as `pick` or `ignore`, cherry-picks
picked commits with `-x`, and records ignored commits in the ignore list. It must run on a clean
`main`; bookkeeping files are left uncommitted for review. If a cherry-pick conflicts, resolve it,
run `git cherry-pick --continue`, and rerun the target; already-picked commits are skipped by their
cherry-pick trailer. `just pick-upstream --dry-run` only prints the classification.

The classifier defaults to `pi --print` with tools and context files disabled. Override the command
with `UPSTREAM_AI_CMD`; it reads the prompt from stdin and must print the JSON array.

## Editor

Open the repository root in VS Code with the [Swift extension](https://marketplace.visualstudio.com/items?itemName=swiftlang.swift-vscode).
Choose Xcode under **Swift: Select Toolchain** if the extension is using Command Line Tools.
SourceKit-LSP reads the root manifest and indexes the workspace in the background. The first
index takes a few minutes. Saving a new Swift file in a target folder is enough to include it.

**F5** builds the signed Debug app with Xcode and starts the debugger. **⌘⇧B** builds and
relaunches the same app. Indexing and test discovery work before either command.

If you used the old setup, move the generated `buildServer.json` and `.compile` out of the root
and run **Developer: Reload Window** once. An old build server can take precedence over SwiftPM.

### Tests in the editor

Open **Testing** in the activity bar to run or debug a test. The extension discovers the root
`LarchcastTests` target and searches `Packages/` for the engine and highlighter tests. In Xcode,
use the **Larchcast** scheme for `LarchcastTests` inside the signed app, `just test` for the app
and package suites together, and `just e2e` for the isolated UI tests.

## Linting

```sh
./Scripts/lint.sh          # lint the whole project
./Scripts/lint.sh --fix    # auto-correct the mechanical subset first
```

[SwiftLint](https://github.com/realm/SwiftLint) checks the Swift sources. `.swiftlint.yml` at
the repo root excludes the generated files and the two off-limits files in `DesignSystem/Scrolling/`.
The comment policy in [standards.md](standards.md#comments) is deliberately not among its rules.

`lint.sh` also runs `check-localizations.js`, which fails on a string missing from any language, a
missing plural form, a stale entry, or a translation whose format specifiers differ from the source.

## Localization

After batching UI source text changes, run `./Scripts/sync-strings.sh` once. It shares the signed
Debug build directory with tests. Without a signing identity, use `./Scripts/sync-strings.sh --unsigned`
to build in `build/strings`.

The script builds, updates the app and calculator catalogs separately and checks translations. If the check
reports missing or stale entries, translate or remove them and run `./Scripts/lint.sh`. It checks
the catalogs without rebuilding. Run the [test suite](testing.md#the-test-suite) with `xcodebuild test`
after catalog changes so the host picks up the updated resources.
See [standards.md](standards.md#localization) for the localization rules.

To see a language without changing the setting, launch the Debug build with
`-AppleLanguages '(de)'`; add `-NSDoubleLocalizedStrings YES` to find labels that truncate.

## Formatting

```sh
./Scripts/format.sh            # format Swift sources, tests and package manifests in place
./Scripts/format.sh --check    # report what would change, write nothing (exit 1 if any)
```

The script uses the Xcode toolchain's `swift-format` and the repo's `.swift-format`. It skips
generated Swift files, SwiftPM build directories and the two protected scrolling primitives,
`EdgeDissolve.swift` and `ThinScrollbar.swift`. Review the diff after formatting because the tool
can also rewrite code.

Two SwiftLint settings matter when reviewing a formatting change.

- `empty_count` is **disabled**. `LauncherRankingRecord.count` tracks hits, so replacing
  `count > 0` with `!isEmpty` would fail to compile.
- `force_try` is an error. `force_cast` warns because the Accessibility bridges check Core Foundation
  type IDs before casting.

Errors block, warnings do not. No CI runs this script, so run it locally before you open a
PR.

## Generated data

Three Swift files are emitted by scripts and must never be hand-edited. Each downloads its source, so
run them online, then commit the result:

```sh
node Scripts/gen-emoji.js            # -> Larchcast/Features/Emoji/Model/EmojiData.generated.swift
                                     #    + Larchcast/Resources/EmojiKeywords/<language>.txt
node Scripts/gen-currencies.js       # -> Packages/CalculatorEngine/Sources/CalculatorEngine/Currency/CurrencyData.generated.swift
node Scripts/gen-countries.js        # -> Packages/CalculatorEngine/Sources/CalculatorEngine/Dates/CountryZoneData.generated.swift
```

`gen-emoji.js` also writes one CLDR keyword pack per language in its `KEYWORD_LOCALES`; adding a
language is one line there. Pass a directory to keep the downloads between runs:
`node Scripts/gen-emoji.js /tmp/emoji-sources`.

`gen-countries.js` joins IANA's `zone.tab` with CLDR's `en` territory names on the ISO 3166 code. Re-run
it when IANA adds or moves a country's zone; see [calculator.md](features/calculator.md#time-zones).

`gen-currencies.js` joins three sources on the ISO code: an explicitly passed **rates snapshot JSON**
whose quote list decides which currencies exist (the fork has no rate endpoint or fetch yet, so the
path is required; a future fork-owned rate service should use the same snapshot, so table and rate
source cannot drift apart), **Unicode CLDR**'s `en` currency data, which supplies display names, signs
and the singular/plural noun, and **CLDR's supplemental currency data**, which says which codes are
still spent anywhere. That last one is not optional: the snapshot carries no retirement metadata and
quotes codes their countries abandoned years ago. Both CLDR files are read from the pinned
`cldr-json` checkout rather than the host's `Intl`, whose output shifts with the local ICU version
and would make the file unreproducible.

Only unambiguous data is emitted. Anything two currencies claim (`dollars`, `pounds`, `krona`) is
left out and decided by hand in `CalcCurrency.contested`. The crypto tickers aren't generated at all:
they have no external source of truth, so `CalcCurrency.crypto` is hand-written, and that same list
is what a future fork-owned rate service should request. Re-run the script when a currency is added
or retired; nothing breaks in the meantime, since an unquoted code just reports "no exchange rate".
