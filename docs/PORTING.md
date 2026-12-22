# Porting decisions and verification

This file records the Part 8 feature-queue decisions and what was verified against the Larchcast
base (`v0.22.0`). Upstream PRs and branches were read from patches or cached branches; none was
merged. Credits are also in [PROVENANCE.md](PROVENANCE.md).

## Extension AI gate and consent

**Decision:** ported the gate, per-extension consent, requested-model routing and
`experimental_decide` from Redcast commits `11c23ca5`, `dcce7c09`, `9a221c99`, `975ecda4` and
`01831ac4`, adapted to Larchcast's single-call streaming host bridge instead of Redcast's pull
`ai.start`/`read`/`cancel` protocol. The local `AI.ask` and `AI.Model` foundation already existed.

- `ExtensionAIPolicy`, `ExtensionAIRefusal`, `ExtensionAIRateLimit`, `ExtensionAIModelRoute` and
  `ExtensionAISettingsStore` implement the gates, prompt bounds, rate limit, vendor matching and
  persistence. New keys (`extensionsAIEnabled`, `extensionsAIHonorsModels`, `extensionsAIModel`,
  `extensionsAIGrants`) are local-only and excluded from backups.
- `ExtensionAIGate` and `ExtensionAIHost` replace the old `ExtensionAIBridge`; `ExtensionHostBridge`
  passes the current context origin (`isActingForUser`) and progress chunks. `ExtensionManager` and
  `ExtensionMenuBarManager` carry user origin and menu-bar action state so background refreshes and
  menu renders cannot spend AI.
- `ExtensionsSettingsView` includes `ExtensionAISettingsSection`; `ExtensionAICoordinator` owns the
  consent dialog and Settings actions. Settings-process edits reach the main app through
  `AppCore.reloadDefaultsStores`.
- `ai.js` implements `AI.experimental_decide` on top of `AI.ask`; `ai-fixtures.mjs` covers the
  decision shapes and malformed input. `RaycastAITests` and `ExtensionAITests` cover streaming,
  retries, consent, origin gates, policy, rate limit, model routing and persistence.
- Credits are in [PROVENANCE.md](PROVENANCE.md).

## Redcast priority 2

**Decision:** ported the priority 2 Redcast commits on 2026-12-22 in steps, each with its own
commit and tests; see PROVENANCE for commit links and credits.

- `312862d0`: custom Quick Action instructions expand through `SnippetTemplateEngine` in
  `QuickActionTemplate`; required `{argument}` values ask in root search through
  `QuickActionArgumentsAccessory`, and `{selection}` names the text rather than duplicating it.
  `QuickActionTests` covers placeholders, arguments and the selection boundary.
- `19a7c0f2`: the result panel gains Continue in AI Chat (⌘J), seeding a fresh window chat through
  `AIChatState.seed` and `AIChatSurfacesState.openSeededInWindow` with the action's route and a
  request above the selection. `QuickActionResultView` hides the button while AI is off.
- `3944de40`: `SendToAIPayload` and `SendToAIActions` add Send to AI and Send to AI Chat to
  Clipboard History and Search Files on ⌘J and ⌘K; files stage through the composer's attachment
  path and long text as a cut note. Dictation History is not in Larchcast's tree, so that screen's
  hookup and `DictationHistoryEntry` initializer are omitted; `SendToAITests` pins the payloads.
- `1295b85a` and `d9f1d56d`: `InlineEntryEditor` adds Change Alias and Change Shortcut rows to
  persistent launcher entries' ⌘K menu, with `InlineAliasDraft` for trimming/cancel/printable
  input and a menu shortcut box reading `ShortcutCaptureSession` states. `AliasActionsTests`
  covers the draft; `RootPaletteView` ends the edit when the menu closes.
- Updated `docs/features/quick-actions.md`, `docs/features/snippets.md`,
  `docs/features/send-to-ai.md`, `docs/features/alias-actions.md`, `docs/features/clipboard.md`,
  `docs/features/file-search.md`, `docs/README.md`, `docs/PROVENANCE.md`, `docs/PORTING.md`,
  `MODIFICATIONS.md` and `Localizable.xcstrings`.

## Redcast ports

**Decision:** ported selected commits from
[alesha-pro/redcast](https://github.com/alesha-pro/redcast) by Alexey Fateev on 2026-12-22,
adapted to the v0.22.0 base. No Redcast branch is merged wholesale.

- Runtime: `querystring.stringify` Node coercion, `buffer.Blob`/`File` exports for `undici`, the
  global undici fetch dispatcher, and `stream.isDisturbed`/`isErrored`/`isReadable` state probes
  (originally from `sermelipharo/tinycast-space` patches 0004, 0008 and 0009).
  `node Scripts/raycast-runtime/fixtures.mjs` from the repository root runs the new
  `Scripts/raycast-runtime/fork-fixtures.mjs` checks.
- HotKeys: `ShortcutRecorder` builds its clear button only while hovered; `ModifierTapMonitor`
  keeps its Accessibility warning visible when macOS creates or leaves the tap disabled after a
  stale grant. The HotKey suites pass with the monitor change.
- Codex helper: `ProcessTree` reaps the app-server's descendants on stop, and a status check with no
  active turn stops the server after reading it. `ProcessTreeTests` covers descendant discovery and
  reaping, and the existing Codex app-server tests cover stop and request behavior.
- Credits and source commit links are in [PROVENANCE.md](PROVENANCE.md).

## Raycast form compatibility

**Decision:** implemented from closed upstream discussions
[abue-ammar/tinycast#1898](https://github.com/abue-ammar/tinycast/discussions/1898) by
[@JackGallowitz](https://github.com/JackGallowitz),
[#1909](https://github.com/abue-ammar/tinycast/discussions/1909) by
[@n0nick](https://github.com/n0nick) and
[#2088](https://github.com/abue-ammar/tinycast/discussions/2088) by
[@Muzosh](https://github.com/Muzosh).

- `useFieldValue` treats a supplied `value` of `null` like an absent value, so text, checkbox,
  dropdown, tag picker and file picker fields take their fallback (`""`, `false` or `[]`) instead of
  handing `null` to `onSubmit`; a controlled date picker keeps `null` as No Date. The Apple Mail
  Share form crashes on `values.cc.split` without this.
- `ExtensionFormView` keeps its direct initial focus and re-states it on the next main-actor turn,
  because SwiftUI drops a focus value set before the field's focus binding mounts. That gives the
  first or `autoFocus` field focus without Tab stopping on the hidden header search field.
- The runtime fixture `Form null values fall back like unset fields` covers every field kind and
  the submitted values. The focus path has no UI test suite; its manual check is in
  `docs/testing.md`.

## Raycast runtime compatibility shims

**Decision:** implemented from closed upstream discussions
[abue-ammar/tinycast#1935](https://github.com/abue-ammar/tinycast/discussions/1935) by
[@kongkk233](https://github.com/kongkk233),
[#1895](https://github.com/abue-ammar/tinycast/discussions/1895) and
[#1920](https://github.com/abue-ammar/tinycast/discussions/1920) by
[@akaready](https://github.com/akaready).

- `TextDecoder` now carries incomplete UTF-8 sequences across chunks with `stream: true`; the runtime
  exposes `TextDecoderStream` over `TransformStream`, whose flush drains the last bytes. Easy
  Dictionary's AI providers decode their response through it.
- `Buffer` gains the legacy constructor: `new Buffer(string, encoding)` decodes like `Buffer.from`
  and `new Buffer(size)` allocates zeros. `createHmac` marks the hash as HMAC explicitly, so an empty
  key no longer falls back to a plain digest; Proton Authenticator's TOTP secrets now differ.
- `structuredClone` clones dates, regular expressions, maps, sets, typed arrays, circular
  references and own properties such as `__proto__` instead of a JSON round trip. `Clipboard.read()`
  reports the first `public.file-url` as a percent-encoded `file://` URL through
  `PasteboardFiles.firstURL`, with the old `.URL` string as fallback; `Clipboard.copy` and `paste`
  parse that URL back in `PasteboardFiles.fileURL`, so EXIF and image-flow extensions can pass
  file values back.
- Fixtures cover `TextDecoderStream` split chunks, legacy `Buffer`/empty-key HMAC and structured
  clones. `PasteboardTests.theFirstFileURLReadsBackAsAPercentEncodedFileURL` covers the file-URL
  read on a private board.

## Extension background refresh JIT leak

**Decision:** implemented from closed upstream discussion
[abue-ammar/tinycast#2137](https://github.com/abue-ammar/tinycast/discussions/2137) by
[@afonsojramos](https://github.com/afonsojramos).

- `LarchcastLaunch.main()` sets `JSC_useConcurrentJIT=false` before any `JSContext` exists. Each
  retired concurrent-JIT worker thread otherwise leaves a 512 KB arena mapped, about 250 MB/day with
  a one-minute background command. The JIT stays enabled and compiles on the extension runtime's
  queue.
- The upstream reporter measured the leak with `vmmap`; this fork has not repeated that measurement
  on the current machine, so only the code path and existing fixtures were verified here.

## Snippet tags and tag filtering

**Decision:** ported from [abue-ammar/tinycast#1538](https://github.com/abue-ammar/tinycast/pull/1538)
by [@Risengan](https://github.com/Risengan).

- `SnippetTag` stores a trimmed name and one of seven label colours. Identity is the
  Unicode-precomposed, lowercased name, so `Work` and `  work ` are one tag; `unique` and
  `proposed` dedupe and pick an unused colour deterministically.
- Snippet markdown frontmatter gains an optional `tags` JSON array of `{name, color}` objects.
  Files without it load with no tags, so existing snippets need no migration. Malformed tags fail
  parse with the source path, like every other invalid frontmatter value.
- `SnippetsStore` builds the tag inventory from enabled snippets. The browser filter matches any
  selected tag; the editor adds chips, suggestions and a pending name, and both the palette header
  and `⌘P` menu expose the filter.
- Backups carry the markdown bytes, so tags travel in the snippets category. Backup coverage is
  pinned by `backupArchivePreservesSnippetTagsAndExistingUntaggedFiles`.
- The upstream tag tests were adapted to Swift Testing; storage, filtering, editor suggestions,
  frontmatter round-trip and backup are covered in `SnippetsTests`.
- `docs/features/snippets.md` documents the tag invariant, frontmatter shape and filter controls.

## Open Graph previews

**Decision:** ported from [abue-ammar/tinycast#1331](https://github.com/abue-ammar/tinycast/pull/1331)
by [@anwarulislam](https://github.com/anwarulislam). Website icons remain not planned.

- `LinkMetadataParser` is Foundation-only: it recognises direct image URLs, prefers Open Graph
  fields over Twitter and HTML fallbacks, decodes entities, resolves relative URLs and ignores
  script, comment and `javascript:` content.
- `LinkOGImageStore` is injectable and owned per instance in production by `LinkOGImageStore.shared`.
  It fetches only through its own ephemeral `URLSession` with `urlCache = nil`, caches metadata in
  memory and under `Caches/<bundle-id>/LinkOGImages/`, keeps decoded bitmaps in a bounded
  `ThumbnailCache`, and drops preview-tier bitmaps on palette dismissal. A second store pointed at
  the same directory reads the disk cache without a request.
- `ClipboardView` shows link thumbnails, a preview stage and title/description rows.
  `LinkPreviewStage` and `ClipboardInfoSection` load into `@State` snapshots before rendering, and
  `ClipboardCoordinator` adds Copy Title and Copy Description.
- `LinkOGImageStoreTests` drives a loopback Node stub (`Fixtures/Clipboard/og-stub.js`) and checks
  the rendered metadata and image, the request counts through memory and disk cache, direct-image
  and metadata-only pages, the 404 path, `urlCache == nil` and preview purge. `LinkMetadataTests`
  covers parser edge cases and `ClipboardItem.webURL`.
- `docs/features/clipboard.md` records the fetch and cache invariant, and `PRIVACY.md` and the website
  privacy page disclose the on-demand page and image request and its cache.
- Favicons for links stay in [not-planned.md](not-planned.md): their host privacy and extra request
  cost are not worth it when the Open Graph image already previews the page.

## DigUp content matches

**Decision:** ported from [abue-ammar/tinycast#1525](https://github.com/abue-ammar/tinycast/pull/1525)
by [@Livvux](https://github.com/Livvux), after a dependency audit.

- **Audit:** [DigUp](https://github.com/ARahim3/DigUp) (bundle `com.abdurrahim.DigUp`) is a public,
  non-archived macOS search app under the MIT licence. Its source adds no copyleft obligation to
  Larchcast, and Larchcast bundles no DigUp code: it only locates an installed copy's
  `Contents/Helpers/digup` through Launch Services. The licence and the lack of archived status
  were checked at the repository above on 2026-12-20.
- Larchcast still creates no content index, history or query cache. Filenames come from the existing
  Spotlight index; contents come only from DigUp's own index and its exclusions.
- A typed, non-empty query starts the helper after filename rows publish. The filter maps onto
  DigUp's kinds; Folders and Archives start no process. Results are capped at 40 helper hits and
  20 appended rows, hidden and ignored paths are dropped, only regular files survive, and
  cancellation terminates the helper. Absence or a failed run yields no rows and no error.
- `FileSearchTests` covers filter mapping and JSON parsing; `FileSearchSessionTests` covers appending
  beneath filename rows without duplicates, dropping stale content matches and cancellation.
  `docs/features/file-search.md` gained the content-match invariant and section.

## x-led currency codes

**Decision:** verified already present in the base; no code change.

The base already has the tokenizer rule that leaves an `x`-led word alone when `CalcCurrency.byName`
names it (and keeps `xor` as the operator), plus the adapted currency tests for `400K xof in €`,
`400k XOF to €`, `10 xof x 2`, `100 xrp to usd` and `-100 xrp`. Currency conversion stays disabled
in this fork (`ForkFeatures.currencyConversionEnabled = false`), and the tests assert the
cache-only conversion output where the offline path applies. Credit to
[@Bionik6](https://github.com/Bionik6) for
[abue-ammar/tinycast#1429](https://github.com/abue-ammar/tinycast/pull/1429).

## Homebrew upgrade relaunch

**Decision:** ported from
[abue-ammar/tinycast#1534](https://github.com/abue-ammar/tinycast/pull/1534) by
[@Mr-Sunglasses](https://github.com/Mr-Sunglasses).

- `BundleReplacementPolicy` compares the running bundle identity (bundle ID, version, build) with
  the installed copy. It keeps running when nothing changed or our own installer is mid-swap, waits
  while a Homebrew process is a descendant or a readiness blocker exists, and only then relaunches.
- `BundleReplacementMonitor` watches the bundle's folder, not the bundle inode, debouncing Homebrew's
  move-out/move-in rename pair. `DescendantProcessScanner` reports live child executable paths so a
  running `brew` upgrade is never quit mid-install.
- `UpdateCoordinator.installedCopyChanged()` re-asks readiness, checks the copy's signature seal
  before launching, and relaunches through the existing `relaunch()` path. `AppCore` starts the
  monitor only on the self-updating channel.
- `UpdatesTests` cover the Homebrew path, wait states, identity mismatch, own-install suppression
  and the normal quit path. `docs/features/updates.md` describes the monitor. No updater trust
  check was weakened; cask `auto_updates` declarations are untouched.

## Dictation start and stop sounds

**Decision:** verified already present in the base; no code change.

`AppSettings.dictationPlaysSounds` exists, `DictationSettingsView` exposes Play sounds,
`DictationCoordinator` gates `DictationCueRunner` on it, and `DictationFieldTests` cover on and off.
The setting is translated in every catalog language. Credit to
[@kruteev](https://github.com/kruteev) for
[abue-ammar/tinycast#1668](https://github.com/abue-ammar/tinycast/pull/1668).

## Clipboard number slots

**Decision:** verified compliant with [not-planned.md](not-planned.md); no net change.

Number shortcuts belong to Favorites in the launcher and to pinned Clipboard entries only. The
Clipboard store and screen keep `pinnedItem(at:in:filter:)` / `activatePinned(at:)`, count only
visible pins, and show digits only beside them; the documentation still says so. The settings
search scope likewise does not bind number-row chords to its rows. Credit to the pre-migration
Larchcast branch `feat/palette-number-slots` (`0a14712`) for the reference implementation.

## Settings search scope

**Decision:** ported from the pre-migration Larchcast branch `feat/settings-search-scope`
(`e76e955`).

- `SettingsSearchCatalog.scopeResults(for:limit:)` makes a bare `?` list every pane once and `?text`
  search rows and panes through the normal ranking.
- `SettingsSearchScreen` is a `PaletteScreen` for the launcher's `?` scope. Enter opens Settings on
  the chosen tab and row; Escape, history and footer behavior stay with the palette because the
  mode remains launcher.
- `RootPaletteView` routes a leading `?` query to the screen when the mode is launcher. Settings
  anchors and rows stay claimed; `Scripts/check-settings-search.js` passes.
- `SettingsHistoryTests.scopeBareQueryBrowsesPanes` and `scopeSearchFindsRows` cover pane browse
  and row search. Credit to the branch author, Larchcast contributors.

## Scheduled background command HUD

**Decision:** ported with a narrow feedback rule from
[abue-ammar/tinycast#1486](https://github.com/abue-ammar/tinycast/pull/1486) by
[@gricials112](https://github.com/gricials112).

- A scheduled or background `no-view` launch previously dropped every feedback call. The chosen
  rule: explicit `showHUD` shows the HUD, and a settled `showToast` or `updateToast` falls back to
  one HUD with `title — message`. An animated toast stays silent until it settles, so progress
  nobody is watching never fires on a timer. Menu-bar refresh ticks stay fully silent.
- `ExtensionRefreshPolicy.backgroundHUD` is the pure decision; `ExtensionHostBridge` routes
  background feedback through it and returns a toast id for `showToast`, so a later style update
  can surface. `ExtensionMenuBarHost` allows HUDs only for background `no-view` commands.
- HUDs never open the palette or a dialog, so an update or HUD does not interrupt the user's
  current task. `ExtensionRefreshTests` covers the HUD text, animated suppression, empty payloads
  and non-feedback calls. `docs/features/extensions.md` records the rule.

## Voice to Quick AI, localhost MCP and bearer auth

The pre-migration Larchcast branch `feat/voice-to-ai` (`850deda`, `8359f76`, `f0c9efc`) was
reviewed piece by piece.

**Ported:** the **Ask AI** dictation destination. `DictationDestination.askAI` sends the finished
transcript to Quick AI through `AppCore`'s existing `quickAICoordinator.ask` closure; it never
pastes or copies. It is shown and accepted only while `settings.aiEnabled` is on, and otherwise
refused with "Turn on AI to dictate questions". No new endpoint, credential or background process
is added, so the user's existing AI settings and consent govern the data. Tests:
`askAIDestinationSendsTranscriptToQuickAIWithoutPastingOrCopying` and
`askAIDestinationRefusesWhenAIIsDisabled` in `DictationFieldTests`. Credit to Larchcast
contributors.

**Rejected:** the localhost MCP server (`TinycastMCPServer`, port 4932), the built-in
`TinycastTools` (`launcher_search` and `launcher_run`) and Basic/bearer auth for Codex URL servers.

- The server added a new long-lived TCP listener to the app, reachable by any local process. Its
  plaintext loopback HTTP carried Basic auth (base64 of username and password) or the same password
  as a bearer token. That password had to be generated, stored and also copied into client launch
  configuration, creating a new credential surface with no TLS story.
- The built-in tools let a model run launcher entries (apps, quicklinks, window commands, Apple
  Shortcuts and extension commands). The branch granted them with one chat-wide `Allow This Chat`
  grant rather than the existing per-call ask for untrusted tools; after that grant, the model
  could invoke actions repeatedly without the user confirming each run, despite the tool
  description promising confirmation.
- The branch prevented backups from enabling the tool flag, which was good, but the architecture
  still conflicts with the project's own rules: MCP is off by default, untrusted servers ask per
  call, and new listening sockets and credentials need a concrete user need. None of the rejected
  pieces is required for voice-to-AI, which reuses the app's existing AI path. The branch remains
  unmerged upstream and available if a future task designs a safer transport with per-call consent
  and scoped tokens.

## Actions menu edge jumps

**Decision:** ported from [abue-ammar/tinycast#1941](https://github.com/abue-ammar/tinycast/pull/1941)
by [@notkainoa](https://github.com/notkainoa).

- With a popover menu open, ⌘↓ highlights its last selectable row and ⌘↑ its first; headers and
  disabled rows are skipped and an empty menu does nothing. Plain ↑/↓ keep stepping one row.
- Both key routes use the jump: `RootPaletteView.handleMenuPanelKey` while the menu search field
  has focus, and the palette's `.onKeyPress` handlers otherwise. The SwiftUI route compares only
  chord keys because arrow presses also carry `.numericPad`, so ⌥⌘↑/↓ still reorder favorites.
- The existing selection scroll observer brings the jumped-to row into view. `docs/features/palette.md`
  and the manual list in `docs/testing.md` record the rule.

## Open items with ⌘1–9

**Decision:** ported from [abue-ammar/tinycast#1863](https://github.com/abue-ammar/tinycast/pull/1863)
by [@reycn](https://github.com/reycn), adapted to the fork's widget row and settings architecture.

- `AppSettings.numberShortcutsOpenItems` is off by default and exposed under Settings → General →
  **Open items with ⌘1–9**. When on, ⌘1–⌘9 open the first nine launcher rows below widgets and any
  lead card, with or without a query; ⌘0 does nothing. Clipboard pins keep their slots.
- `LauncherList.itemSlots` badges the same non-header, non-card rows. `LauncherScreen.itemRow`
  maps the slot past the widget row and lead card, shared with `launchFavorite`'s `entryStart`.
- The setting is mirrored in `settings.json` (`general.numberShortcutsOpenItems`), carried by
  settings backups and migration, and classified in `SyncSettingScope`.
- The upstream snippet-pin commits in the PR branch were already present in the base; only the
  numbering feature, its strings, settings wiring, tests and docs were ported. `docs/not-planned.md`
  no longer lists the request.

## Upstream forks and PRs (2026-12-22)

Scanned the forks and closed PRs of `abue-ammar/tinycast` (696 direct forks, 349 ahead of upstream;
402 external PRs, all closed). Adopted the changes that fit the current fork without broadening
permissions, adding dependencies or needing new localization:

- **Wide Detail images** from [@vacekj](https://github.com/vacekj)'s
  [vacekj/tinycast@011a8e86](https://github.com/vacekj/tinycast/commit/011a8e86): an asked-for
  `?raycast-width=` wider than the pane is kept and scrolls horizontally instead of shrinking.
  `ExtensionMarkdownImage` uses `ViewThatFits` with a horizontal `ScrollView`; the no-width path is
  unchanged.
- **Keyword snippet paste** from [@quguai](https://github.com/quguai)'s
  [quguai/tinycast@66d540bc](https://github.com/quguai/tinycast/commit/66d540bc): a nonempty keyword
  expansion takes the clipboard loan before deleting the keyword and pastes as one operation. Empty
  expansions still only delete the keyword; no-keyword short single-line expansions stay Unicode
  keystrokes. `TextReplacementPolicy` holds both rules for the suite.
- **Exclusive system chords** from [@gillkyle](https://github.com/gillkyle)'s
  [abue-ammar/tinycast#1873](https://github.com/abue-ammar/tinycast/pull/1873): `KeyShortcut` reads
  enabled `CopySymbolicHotKeys` entries; `HotKeyCenter` claims a matching chord exclusively and falls
  back to shared registration if another app owns it. Arrows and F-keys claim both spellings because
  the system list carries fn implicitly. The cache refreshes when recording ends.
- **Apple Shortcuts input** from [@xpepper](https://github.com/xpepper)'s
  [abue-ammar/tinycast#1876](https://github.com/abue-ammar/tinycast/pull/1876): an optional inline
  **Input** field beside search adds `--input-path -` and passes the text through `ToolRunner`'s
  standard input; a blank field keeps the old `shortcuts run <uuid>` invocation. Deeplinks fill the
  same field, and the tool writes input off-main with `F_SETNOSIGPIPE` so an early-exiting shortcut
  cannot kill Larchcast.
- **Window activation** from [@luangjokaj](https://github.com/luangjokaj)'s
  [luangjokaj/tinycast@5be24075](https://github.com/luangjokaj/tinycast/commit/5be24075) (after
  `3f0d974c`): `AppActivation.ensureActive` asks LaunchServices when `NSApp.activate()` is refused,
  swallows its own reopen, and runs the window raise or Settings activation once the app is active.
  `AppDelegate`, `AppWindowController` and `SettingsProcessController` use it.
- **Shift chords on non-typing keys** from [@MJYKIM99](https://github.com/MJYKIM99)'s
  [MJYKIM99/tinycast@28857432](https://github.com/MJYKIM99/tinycast/commit/28857432): ⇧ with Space,
  Return, Tab, arrows or function keys is bindable, while ⇧A and other typing keys still refuse.
  `KeyShortcut` and `HotKeySpelling` share the rule and tests.

Checked and left for later because they need broader product, settings or localization work:
@FredrikZeiner's fallback usage ordering (#1798), @rockia's Show in Dock setting (#1942),
@2001Y's Show in Finder / Connect to Server commands (#1857) and @yliu's regex custom-command alias
(#1867). @alesha-pro's Redcast fixes are already covered by the open `fix/redcast-ports` PR. Other
forks are personal builds, stale history, localizations (not planned) or superseded by these ports.

## Already present or checked branches

| Item | Result |
| ---- | ------ |
| [abue-ammar/tinycast#1660](https://github.com/abue-ammar/tinycast/pull/1660) — AI custom headers (@yidingww) | Present in the base: `AIRequestHeaders`, connection editor storage and `AIProviderTests+Catalog` cover replacement, validation and empty headers. No change. |
| [abue-ammar/tinycast#1396](https://github.com/abue-ammar/tinycast/pull/1396) — extension store (@domainus) | Present in the base: `ExtensionStorePanel`, `ExtensionStoreResponse` and `ExtensionStoreClient`; the store remains the unofficial endpoint and is credited in `PROVENANCE.md`. No change. |
| [abue-ammar/tinycast#1255](https://github.com/abue-ammar/tinycast/pull/1255) — iCloud Sync (@abue-ammar) | Present but disabled in the fork: `ForkFeatures.cloudSyncEnabled = false`, no iCloud entitlement, no iCloud settings pane. No change. |
| `fix/issue-1389` — fstat read fix | Present in the base: `ExtensionNodeShims` probes with `O_NONBLOCK`, classifies with `fstat`, and `ExtensionHostBridge` shares `targetURL(for:)`. No change. |
| `feat/dictation-live-insertion` | Present in the base and covered by the existing dictation suites. No change. |
| `fix/palette-memory-retention` | Ported the closure change from `b8f8fc4`: `ExtensionShortcutKeys` resolves the active extension command at fire time instead of capturing the render's screen snapshot. `docs/features/palette.md` notes the retention rule. |
| `rfc/address-row-by-digit` | Not ported and not in the queue. It gives every visible row a bare `⌘`-digit and moves favorites and pins to `⌥⌘`, which contradicts [not-planned.md](not-planned.md). |
