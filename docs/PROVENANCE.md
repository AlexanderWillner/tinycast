# Provenance and attribution

Larchcast is a modified version of **Tinycast** by Abue Ammar.

## Upstream

- Source: <https://github.com/abue-ammar/tinycast>
- Base: tag `v0.22.0`, commit `9b36e135d26c1a3c446012e0ca9d372408fa0c94`
- License: GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`)
- Fork copyright: **Copyright (C) 2026 Larchcast contributors**
- Modification date of this fork base: 2026-12-19

The upstream copyright and licence are preserved in [`LICENSE`](../LICENSE). Third-party material
and notices are in [`NOTICE.md`](../NOTICE.md). Changed areas and the changed-file list per release
are in [`MODIFICATIONS.md`](../MODIFICATIONS.md), as required by the AGPL. Upstream names and links
appear only for attribution, migration and provenance; Larchcast implies no endorsement by Tinycast
or Raycast and reuses no upstream logos or artwork.

Releases publish `<Name>-<version>-source.tar.gz` (Larchcast source) next to the binary, and the
tag stays public. The AGPL notices (`LICENSE`, `NOTICE.md`, `MODIFICATIONS.md`) are bundled in the
app and are not removed from source distributions.

## Contribution licensing (inbound = outbound)

- Larchcast contributions are licensed under **AGPL-3.0-or-later**, the same terms as the project.
- Every commit must carry a **Developer Certificate of Origin** sign-off (`Signed-off-by`, added by
  `git commit -s`). See [`CONTRIBUTING.md`](../CONTRIBUTING.md).
- Larchcast has **no CLA**. Upstream's
  [`CONTRIBUTOR_LICENSE_AND_FEEDBACK_AGREEMENT.md`](../CONTRIBUTOR_LICENSE_AND_FEEDBACK_AGREEMENT.md)
  is kept in history for attribution and is marked not applicable to Larchcast. Upstream PRs that
  came under that agreement were submitted under AGPL-3.0-or-later-compatible terms; see the credit
  rules below.

## Ported PRs and work queue credit

The work queue comes from the pre-migration Larchcast branches and the upstream Tinycast PRs listed
below. All upstream Tinycast PRs below were checked on 2026-12-19 (with PRs #1863 and #1941 checked
on 2026-12-21, and PRs #1873 and #1876 checked on 2026-12-22) and are **closed and unmerged**
upstream. Port from patches or branches with credit; never merge upstream `main`.

| Source | Author | Title | Planned work | Credit and provenance |
| ------ | ------ | ----- | ------------ | --------------------- |
| [abue-ammar/tinycast#1592](https://github.com/abue-ammar/tinycast/issues/1592) | [@twiceyuan](https://github.com/twiceyuan) | got-based extensions break on 5 Node-semantics gaps (Lark Documents repro) | Part 9 (runtime compatibility wave) | Bug report and repro credit: twiceyuan. Fixed with fixtures. |
| [abue-ammar/tinycast#1465](https://github.com/abue-ammar/tinycast/pull/1465) | [@gricials112](https://github.com/gricials112) | MCP: route by wire-name lookup, negotiate handshake, stream HTTP, fall back to HTTP+SSE, import from clipboard | Part 9 | Closed unmerged. Credit gricials112; port missing pieces with tests. |
| [abue-ammar/tinycast#1464](https://github.com/abue-ammar/tinycast/pull/1464) | [@gricials112](https://github.com/gricials112) | Implement AI.ask, AI.Model and canAccess(AI) on the user's Settings → AI routes | Part 9 | Closed unmerged. Credit gricials112; keep keys on configured routes only. |
| [abue-ammar/tinycast#1660](https://github.com/abue-ammar/tinycast/pull/1660) | [@yidingww](https://github.com/yidingww) | Add custom request headers to AI API connections | Part 8 (verify; present in v0.22.0) | Closed unmerged. Verify existing behavior and mark in `PORTING.md`; credit yidingww if patched. |
| [abue-ammar/tinycast#1534](https://github.com/abue-ammar/tinycast/pull/1534) | [@Mr-Sunglasses](https://github.com/Mr-Sunglasses) | Relaunch when Homebrew upgrades Tinycast from inside Tinycast | Part 8 | Closed unmerged. Credit Mr-Sunglasses; port with Homebrew relaunch tests. |
| [abue-ammar/tinycast#1668](https://github.com/abue-ammar/tinycast/pull/1668) | [@kruteev](https://github.com/kruteev) | Add optional start and stop sounds for Dictation | Part 8 | Closed unmerged. Credit kruteev; add the setting toggle and tests. |
| [abue-ammar/tinycast#1538](https://github.com/abue-ammar/tinycast/pull/1538) | [@Risengan](https://github.com/Risengan) | Add snippet tags and tag filtering | Part 8 | Closed unmerged. Credit Risengan; port with tests. |
| [abue-ammar/tinycast#1372](https://github.com/abue-ammar/tinycast/pull/1372) | Larchcast contributors | RFC: import setup from Alfred preferences | Parts 7 and 8 (Alfred reader, migration) | Closed unmerged upstream; the pre-migration branch `feat/alfred-import` (`a38dfd5`, 7 commits) feeds Part 7. Credit Larchcast contributors. |
| [abue-ammar/tinycast#1371](https://github.com/abue-ammar/tinycast/pull/1371) | Larchcast contributors | RFC: invoke quicklink searches by keyword | Parts 7 and 8 | Closed unmerged upstream; pre-migration branch. Credit Larchcast contributors. |
| [abue-ammar/tinycast#1429](https://github.com/abue-ammar/tinycast/pull/1429) | [@Bionik6](https://github.com/Bionik6) | Read x-led currency codes after an amount | Part 8 | Closed unmerged. Credit Bionik6; port with tests. |
| [abue-ammar/tinycast#1331](https://github.com/abue-ammar/tinycast/pull/1331) | [@anwarulislam](https://github.com/anwarulislam) | Show Open Graph preview image, title, and description for links in clipboard history | Part 8 | Closed unmerged. Credit anwarulislam; port with tests. |
| [abue-ammar/tinycast#1525](https://github.com/abue-ammar/tinycast/pull/1525) | [@Livvux](https://github.com/Livvux) | Add DigUp content matches to Search Files | Part 8 | Closed unmerged. Credit Livvux; audit DigUp dependency and licence before porting. |
| [abue-ammar/tinycast#1486](https://github.com/abue-ammar/tinycast/pull/1486) | [@gricials112](https://github.com/gricials112) | Show HUDs from scheduled background extension commands | Part 8 (design call) | Closed unmerged. Credit gricials112; decide and document the HUD behavior. |
| [abue-ammar/tinycast#1396](https://github.com/abue-ammar/tinycast/pull/1396) | [@domainus](https://github.com/domainus) | Add a native Raycast-style extension store | Part 8 (verify) | Closed unmerged; present in v0.22.0. Credit domainus. Store search stays unofficial. |
| [abue-ammar/tinycast#1255](https://github.com/abue-ammar/tinycast/pull/1255) | [@abue-ammar](https://github.com/abue-ammar) | Add iCloud Sync | Part 8 (verify; CloudSync disabled in fork) | Closed unmerged; present in v0.22.0 with CloudSync off until an own container exists. Credit Abue Ammar. |
| [abue-ammar/tinycast#1863](https://github.com/abue-ammar/tinycast/pull/1863) | [@reycn](https://github.com/reycn) | Open launcher rows with ⌘1–9 behind a general toggle | Part 8 | Closed unmerged upstream. Ported as opt-in `numberShortcutsOpenItems`; credit reycn. |
| [abue-ammar/tinycast#1941](https://github.com/abue-ammar/tinycast/pull/1941) | [@notkainoa](https://github.com/notkainoa) | Actions menu: jump to the first or last action with ⌘↑ and ⌘↓ | Part 8 | Closed unmerged upstream. Ported with credit to notkainoa. |
| [abue-ammar/tinycast#1873](https://github.com/abue-ammar/tinycast/pull/1873) | [@gillkyle](https://github.com/gillkyle) | Claim every enabled macOS shortcut chord, not only the emoji one | Fork/PR waves | Closed unmerged upstream. Ported with credit to gillkyle. |
| [abue-ammar/tinycast#1876](https://github.com/abue-ammar/tinycast/pull/1876) | [@xpepper](https://github.com/xpepper) | Pass typed input to Apple Shortcuts from the launcher | Fork/PR waves | Closed unmerged upstream. Ported with credit to xpepper. |

### Upstream main commits ported

Cherry-picked from upstream `main` on 2026-12-25 with `just pick-upstream`; no upstream branch was
merged. The full triage at `d86200bc` is recorded in `Scripts/upstream-ignore.txt`.

| Source | Author | Change | Credit and provenance |
| ------ | ------ | ------ | --------------------- |
| [abue-ammar/tinycast#2146](https://github.com/abue-ammar/tinycast/pull/2146) | [@abue-ammar](https://github.com/abue-ammar) | Keep palette search text level when focus changes | Credit abue-ammar; adapted to Larchcast's inline arguments and extension forms, adding `PaletteSearchFieldTests`. |
| [abue-ammar/tinycast#2156](https://github.com/abue-ammar/tinycast/pull/2156) | [@notsoshu](https://github.com/notsoshu) | Let users browse discovered models in the API connection editor | Credit notsoshu; kept Larchcast's Keychain lookup and translated the new strings. |
| [abue-ammar/tinycast#2164](https://github.com/abue-ammar/tinycast/pull/2164) | [@abue-ammar](https://github.com/abue-ammar) | Show clearer prompts in empty launcher widgets | Credit abue-ammar; omitted the native extension widget and rebranded Tinycast strings. |
| [abue-ammar/tinycast#2165](https://github.com/abue-ammar/tinycast/pull/2165) | [@abue-ammar](https://github.com/abue-ammar) | Let Compact Mode show widgets below search | Credit abue-ammar; omitted CloudSync scope wiring for Larchcast's disabled iCloud Sync. |
| [abue-ammar/tinycast#2169](https://github.com/abue-ammar/tinycast/pull/2169) | [@abue-ammar](https://github.com/abue-ammar) | Keep six-digit codes as text in Clipboard History | Credit abue-ammar; applied directly with tests. |
| [abue-ammar/tinycast#2171](https://github.com/abue-ammar/tinycast/pull/2171) | [@abue-ammar](https://github.com/abue-ammar) | Show microphone mute changes in the volume HUD | Credit abue-ammar; kept Larchcast's HUD metrics and skipped upstream website docs. |

### Pipcast PRs ported

All four PRs below were read from `mSarheed/pipcast` on 2026-12-22 and adapted to the Larchcast
tree; none was merged from its `main`. `mSarheed/pipcast` is **AGPL-3.0-or-later**, compatible with
Larchcast's inbound-equals-outbound terms.

| Source | Author | Change | Credit and provenance |
| ------ | ------ | ------ | --------------------- |
| [mSarheed/pipcast#40](https://github.com/mSarheed/pipcast/pull/40) | [@mSarheed](https://github.com/mSarheed) | Fill `http.STATUS_CODES` and `http.METHODS` with Node's tables | Credit mSarheed; ported with runtime fixtures for both tables and shared `https` references. |
| [mSarheed/pipcast#51](https://github.com/mSarheed/pipcast/pull/51) | [@mSarheed](https://github.com/mSarheed) | Show a List or Grid's controlled `searchText` in the search bar and centre non-square icons before fitting | Credit mSarheed; adapted to `ExtensionSearchState`, `ExtensionManager`, `ExtensionCoordinator` and `ExtensionIconCache`, with Swift Testing coverage. |
| [mSarheed/pipcast#2](https://github.com/mSarheed/pipcast/pull/2) | [@mSarheed](https://github.com/mSarheed) | Search the child's `env.PATH` for executables and return Node-shaped spawn errors | Credit mSarheed; ported in `ExtensionAsyncProcess`, `ExtensionNodeShims`, the runtime and fixtures. |
| [mSarheed/pipcast#11](https://github.com/mSarheed/pipcast/pull/11) | [@mSarheed](https://github.com/mSarheed) | Queue OAuth browser authorization so concurrent sign-ins wait | Credit mSarheed; Larchcast already had the cancellation recovery, so the JS queue and OAuth fixtures were ported while the host guard stays as backstop. |

### Fork commits ported

All commits below were read from each fork on 2026-12-22 and adapted to the Larchcast tree; none
was merged from upstream.

| Source | Author | Change | Credit and provenance |
| ------ | ------ | ------ | --------------------- |
| [vacekj/tinycast@011a8e86](https://github.com/vacekj/tinycast/commit/011a8e86) | [@vacekj](https://github.com/vacekj) | Scroll wide extension detail images sideways instead of shrinking them | Credit vacekj; adapted to `ExtensionMarkdownImage` and documented in `docs/features/extensions.md`. |
| [quguai/tinycast@66d540bc](https://github.com/quguai/tinycast/commit/66d540bc) | [@quguai](https://github.com/quguai) | Paste keyword snippet expansions as a single operation | Credit quguai; pure delivery rules and suite coverage in `TextReplacementPolicy`, docs in `docs/features/snippets.md`. |
| [luangjokaj/tinycast@5be24075](https://github.com/luangjokaj/tinycast/commit/5be24075) | [@luangjokaj](https://github.com/luangjokaj) | Activate through LaunchServices instead of the deprecated call | Credit luangjokaj; `Platform/AppActivation.swift`, documented in `docs/architecture.md`. |
| [MJYKIM99/tinycast@28857432](https://github.com/MJYKIM99/tinycast/commit/28857432) | [@MJYKIM99](https://github.com/MJYKIM99) | Allow a Shift chord on a key that types nothing | Credit MJYKIM99; `KeyShortcut` and `HotKeySpelling` rule with tests, documented in `docs/features/hotkeys.md`. |

### Integrated upstream issue and discussion ports

These reports were closed upstream without a fix. Larchcast implemented the fixes from the public
requests and discussions; the merges credit the original reporters here and in the PR description.

| Source | Author | Fix | Credit and provenance |
| ------ | ------ | --- | --------------------- |
| [abue-ammar/tinycast#1898](https://github.com/abue-ammar/tinycast/discussions/1898) | [@JackGallowitz](https://github.com/JackGallowitz) | Form `value={null}` falls back like an unset field | Closed discussion. Credit JackGallowitz. |
| [abue-ammar/tinycast#1909](https://github.com/abue-ammar/tinycast/discussions/1909) | [@n0nick](https://github.com/n0nick) | Extension form initial focus and hidden-header Tab trap | Closed discussion. Credit n0nick. |
| [abue-ammar/tinycast#2088](https://github.com/abue-ammar/tinycast/discussions/2088) | [@Muzosh](https://github.com/Muzosh) | Extension forms open with no field focused | Closed discussion. Credit Muzosh. |
| [abue-ammar/tinycast#1935](https://github.com/abue-ammar/tinycast/discussions/1935) | [@kongkk233](https://github.com/kongkk233) | Add `TextDecoderStream` to the extension runtime | Closed discussion. Credit kongkk233. |
| [abue-ammar/tinycast#1895](https://github.com/abue-ammar/tinycast/discussions/1895) | [@akaready](https://github.com/akaready) | Legacy `Buffer` constructor and empty HMAC key | Closed discussion. Credit akaready. |
| [abue-ammar/tinycast#1920](https://github.com/abue-ammar/tinycast/discussions/1920) | [@akaready](https://github.com/akaready) | `Clipboard.read()` file URL and `structuredClone` values | Closed discussion. Credit akaready. |
| [abue-ammar/tinycast#2137](https://github.com/abue-ammar/tinycast/discussions/2137) | [@afonsojramos](https://github.com/afonsojramos) | Disable concurrent JIT before the extension runtime boots | Closed discussion. Credit afonsojramos. |

### Pre-migration Larchcast branches

Branches in the pre-migration Larchcast fork were audited for the same work queue. Where a port
lands, the PR or commit credits the branch and its author, and `MODIFICATIONS.md` records the changed
files.

| Branch | Tip | Plan mapping |
| ------ | --- | ------------ |
| `feat/alfred-import` | `a38dfd5` | Alfred reader and import step; feeds automatic migration in Part 7 |
| `feat/voice-to-ai` | `f0c9efc` | Evaluate in Part 8: localhost MCP server, voice to Quick AI, bearer auth; needs auth and privacy review |
| `feat/dictation-live-insertion` | `cabb780` | Verify in Part 8; already present in v0.22.0, skip if verified, record in `PORTING.md` |
| `rfc/address-row-by-digit` | `048c85d` | Not ported: conflicts with the pinned-and-favorites-only number-slot rule; recorded in `PORTING.md` |
| `fix/issue-1389` | `2dbc9af` | Verify in Part 8; fstat read fix present in v0.22.0, skip if verified, record in `PORTING.md` |
| `fix-homebrew-depends-on-macos` | `3209150` | Part 11 reference only (Pipcast-branded cask `depends_on` symbol form); no merge |
| `feat/palette-number-slots` | `0a14712` | Part 8 |
| `feat/settings-search-scope` | `e76e955` | Part 8 |
| `feat/tinycast-switch` | `9154061` | Part 7 (automatic Tinycast/Pipcast migration) |
| `fix/palette-memory-retention` | `8a911a6` | Verify in Part 8; closure fix from `b8f8fc4` ported and recorded in `PORTING.md` |
| `docs/agents-contributing` | `1444afe` | Part 3 (this governance work): AGENTS points outside contributors at CONTRIBUTING; commit-style rule simplified |

The ready-to-create issue files for these items are in
[`.github/issue-seeds/`](../.github/issue-seeds/); `node Scripts/seed-issues.js` creates them after the
repository exists. Decisions, rejected pieces and verification for Part 8 are recorded in
[`PORTING.md`](PORTING.md).

## Redcast Extension AI ports

| Source | Author | Title | What Larchcast took |
| ------ | ------ | ----- | ------------------- |
| [`11c23ca5`](https://github.com/alesha-pro/redcast/commit/11c23ca547918b7f011c27fb208e35c519cc53a5) | Alexey Fateev | Spend extension AI only in a command the user opened | Origin gates and context origin propagation |
| [`dcce7c09`](https://github.com/alesha-pro/redcast/commit/dcce7c09fbb11fb2b55e86d49bb0b74ff42e113b) | Alexey Fateev | Keep only a chosen answer to an extension's AI question | Per-extension consent and grant store |
| [`9a221c99`](https://github.com/alesha-pro/redcast/commit/9a221c9938f8761037587b91ee26143a33edbd02) | Alexey Fateev | Honour an extension's requested AI model and creativity | Model routing, creativity levels and dangling-route repair |
| [`975ecda4`](https://github.com/alesha-pro/redcast/commit/975ecda4c32fa0404dfdbe1b77bfee5e0b44b190) | Alexey Fateev | Let a menu-bar item's action use extension AI | Menu-bar action origin gate |
| [`01831ac4`](https://github.com/alesha-pro/redcast/commit/01831ac4d0b1b8cb979742434279a128681b0507) | Alexey Fateev | Answer AI.experimental_decide with the extension model | `experimental_decide` and fixtures |

## Redcast priority 2 ports

| Source | Author | Title | What Larchcast took |
| ------ | ------ | ----- | ------------------- |
| [`312862d0`](https://github.com/alesha-pro/redcast/commit/312862d0b7a299316ffcd05b506943432abe15f1) | Alexey Fateev | Expand snippet placeholders in custom Quick Action prompts | `QuickActionTemplate`, inline argument fields and placeholder docs/tests |
| [`19a7c0f2`](https://github.com/alesha-pro/redcast/commit/19a7c0f228c65f65bd480b19566499c01f9b094a) | Alexey Fateev | Continue a Quick Action result in AI Chat | Continue in AI Chat (⌘J), seeded chat and prompt credit |
| [`3944de40`](https://github.com/alesha-pro/redcast/commit/3944de4074bb45844cb64d14c47b0695c75884b9) | Alexey Fateev | Send a clipboard entry, a file or a dictation to Quick AI with ⌘J | `Features/SendToAI`, Clipboard and File Search hooks; Dictation History hooks omitted because that feature is not in this tree |
| [`1295b85a`](https://github.com/alesha-pro/redcast/commit/1295b85a38e57b3f1bf5ee9b5be5f6bb182eaa01), [`d9f1d56d`](https://github.com/alesha-pro/redcast/commit/d9f1d56d54953ca9f430969fed231c9d12543885) | Alexey Fateev; upstream credits [subhashjha](https://github.com/subhashjha) and [sermelipharo](https://github.com/sermelipharo) | Change an entry's alias and shortcut from its ⌘K menu; show the recording state | `Features/AliasActions`, inline alias/shortcut editor and recording box |

## Redcast ports

Selected commits from [alesha-pro/redcast](https://github.com/alesha-pro/redcast) by Alexey Fateev
were ported on 2026-12-22 and adapted to Larchcast's v0.22.0 base. Redcast is an independent
AGPL-3.0-or-later fork of Tinycast; no Redcast branch or release is merged wholesale.

| Source | Author | Title | What Larchcast took |
| ------ | ------ | ----- | ------------------- |
| [`a2e01a8f`](https://github.com/alesha-pro/redcast/commit/a2e01a8fab583fb6e0465ca4ddb085ea1b001324) | Alexey Fateev, from [`sermelipharo/tinycast-space`](https://github.com/sermelipharo/tinycast-space) patch 0004 | Coerce querystring values like Node | `querystring.stringify` coercion and fixture |
| [`9ea74acf`](https://github.com/alesha-pro/redcast/commit/9ea74acf30ed480a6a00d655e8430d1c847e79a4) | Alexey Fateev, from `sermelipharo/tinycast-space` patch 0008 | Re-export Blob and File from buffer | `buffer` exports for `undici` and fixture |
| [`490e9f91`](https://github.com/alesha-pro/redcast/commit/490e9f9189c295a01d87d4ac0178b769e372dd73) | Alexey Fateev, from `sermelipharo/tinycast-space` patch 0009 | Send bundled undici requests through the fetch bridge | Dispatcher, stream state probes and fixtures |
| [`273f1403`](https://github.com/alesha-pro/redcast/commit/273f1403f720348c521ba73a096d59fa91f1939d) | Alexey Fateev | Build a recorder's clear button only under the pointer | `ShortcutRecorder` hover-only button |
| [`aa967d37`](https://github.com/alesha-pro/redcast/commit/aa967d376742f626f6c832dc253698d46573b91b) | Alexey Fateev | Warn when macOS keeps the modifier tap disabled | `ModifierTapMonitor` warning state |
| [`7e4e1490`](https://github.com/alesha-pro/redcast/commit/7e4e1490006d7a841bf900dd73d5e6d898e277ce), [`e4147bc0`](https://github.com/alesha-pro/redcast/commit/e4147bc0a600750c8ea9b4ec7ece7d55d1e80208) | Alexey Fateev | Keep the Codex helper up only while it is used; move `ProcessTree` | Stop after a check without an active turn and reap the helper's process tree |

## Porting rules

- Credit the author by GitHub handle in the PR description, the commit when appropriate, and the
  entry here. Link the source PR or issue. Never imply the author endorses Larchcast.
- Upstream PRs were closed unmerged under upstream's CLA, which grants an AGPL-3.0-or-later-compatible
  licence. **Confirm each author's permission where the provenance is unclear, or reimplement the
  change.** Do not copy code whose provenance is unclear.
- Larchcast contributors authored the pre-migration branches listed above.
- Port from patches or branches, never merge upstream `main`. Upstream removed the JavaScriptCore
  runtime (#2143) and deletes legacy Raycast data at launch (#2144); the runtime guard rejects both.
- Every port adds tests that fail without the change and updates [`MODIFICATIONS.md`](../MODIFICATIONS.md).
- Never publish a compatibility result that a run did not measure; see
  [`docs/COMPATIBILITY.md`](COMPATIBILITY.md).

## Reports and verification

Checked on 2026-12-19: upstream `v0.22.0` at `9b36e135`; the listed upstream PRs (all closed,
unmerged); the branch tips listed above. Extension issue and discussion ports were checked on
2026-12-22. Upstream `main` was triaged on 2026-12-25 at `d86200bc`, porting the six merged PRs
listed above. Every PR, issue and discussion number in this document belongs to the repository linked
beside it.
