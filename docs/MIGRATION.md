# Migration from Tinycast, Raycast, Alfred and Pipcast

Larchcast adopts existing launcher data automatically on first launch. After onboarding, or on the
first launch after updating an existing install, it looks for Tinycast, Raycast, Alfred, Pipcast and
Larchcast backup files, reads them without changing them, and imports what it finds. Originals stay
where they are and are never deleted, moved or modified.

The read-only list of source locations lives in
[`Larchcast/Platform/LegacyDataLocations.swift`](../Larchcast/Platform/LegacyDataLocations.swift).
The migration code lives in `Larchcast/Features/Migration/`.

## First-run flow

Migration runs after the welcome screen and before the app is ready:

1. Discover supported sources automatically; there is no category picker. The onboarding import
   step names what it found when a source exists; the Raycast file picker is shown when nothing was
   found automatically or when a Raycast source was found.
2. Read each source, including the full preferences plist when a Tinycast or Pipcast install never
   enabled its `settings.json` mirror. SQLite databases and backup archives are copied into a
   temporary workspace before opening, so a changing source cannot be written to during the run.
3. Merge everything field by field and show one summary with counts, conflicts and skipped items.
4. One confirmation lets executable commands, third-party extensions and capability switches pass.
   **Skip Commands and Switches** imports only the safe data; **Allow and Import** imports
   everything listed in the review block.
5. Save `migration.json` in Larchcast's Application Support folder with the version, sources,
   counts, conflicts and skipped items, then remove the temporary workspace. The marker makes the
   automatic run happen once. **Settings → Import → Re-run migration** runs it again on demand.
   A failed read leaves existing Larchcast data intact and can be retried from the summary.

Skipped items are named in the summary, never silently dropped. A Raycast export cannot be read
before its passphrase is known, so the flow shows one passphrase field for that file and then reads
everything automatically.

## Sources and what migrates

| Source | Where it is found | What migrates |
| ------ | ----------------- | ------------- |
| Tinycast | `~/.config/tinycast/settings.json` (also `tinycast-dev` and `tinycast-beta`), preferences plists for `com.abueammar.tinycast*` and `com.tinycast.app*`, support folders under `~/Library/Application Support/`, and the newest `.tinycast` backup in Downloads, Desktop or Documents when no live Tinycast data is present | Every preference held in the preferences plist, with `settings.json` filling any gap: appearance, launcher, search, file search, clipboard, emoji, calendar, window management including layouts, rooms and custom sizes, AI, dictation, quick action, MCP metadata, extension paths, input source, meeting browser, palette geometry and widget choices; hotkeys, favorites, aliases, search scope, snippets, notes, clipboard history, launcher learning, pinned emoji, quicklinks, custom commands, custom folder paths, built extensions and per-extension data (preferences, LocalStorage, cache, accessory picks, OAuth tokens, command metadata) |
| Pipcast | `~/.config/pipcast/settings.json` (also `pipcast-dev` and `pipcast-beta`), its preferences plists, support folders under `~/Library/Application Support/` | The same categories as Tinycast; extension data is adopted the same way |
| Raycast | Built extensions in `~/.config/raycast/extensions` and `~/.config/raycast-x/extensions`; scripts in `~/.config/raycast/script-commands`; newest valid `RAYCFG3` `.rayconfig` export in Downloads, Desktop or Documents | Extensions and script commands copy without a passphrase. Settings, aliases, hotkeys, clipboard history, snippets, quicklinks and emoji come from the encrypted export after its passphrase is entered; skipped shortcuts and missing clipboard images are reported |
| Alfred | `~/Library/Application Support/Alfred/Alfred.alfredpreferences`, or the sync folder named in Alfred's preferences plist | Search scope, palette and clipboard hotkeys, snippets with Alfred template syntax converted for Larchcast, bookmarks, custom searches, default searches with known templates, and compatible workflows as custom commands. Plain plists and JSON only; no Keychain read and no passphrase |
| Larchcast and legacy backups | The newest `.larchcast`, `.pipcast`, `.tinycast` or `.raycast` archive in Downloads, Desktop or Documents | Format 2 `.larchcast` archives and format 1 legacy archives: settings, hotkeys, favorites, aliases, snippets, notes, clipboard history, launcher learning, quicklinks, custom commands, window layouts, rooms and custom sizes |

## Merge rules

- Settings merge field by field; a field the first source supplies wins over a later source's
  different value, and the difference is reported as a conflict.
- Snippets deduplicate by name; notes deduplicate by title and body; clipboard entries deduplicate
  by kind and text or image name.
- Imported quicklinks keep their identifiers and merge into the quicklink library. A name collision
  with a different destination is reported and the existing row stays; aliases and hotkeys follow
  the mapped quicklink identifier.
- Hotkeys merge per action. A conflicting shortcut keeps the earlier source and is reported; a
  shortcut already used by another action is never stolen.
- Snippet hotkeys are remapped to the imported file names; custom folder selections from a source
  replace the default snippets or notes folder, and a selected folder inside the legacy data folder
  is skipped in favour of copying those files.
- Launcher learning replaces the matching table only when a source supplies one.
- Preferences outside the backup schema (AI, dictation, quick actions, MCP servers, widget choices,
  palette geometry, extension paths) merge key by key; a conflicting key keeps the earlier source
  and is reported.
- Window layouts, rooms and custom sizes merge by identifier and name into what Larchcast already
  holds, without replacing local records.
- Capability switches (including AI, MCP servers and clipboard text search) and executable items
  (commands, extensions, MCP servers) are restored only after the single confirmation. The
  migration never turns them on in the background or on a failed run.

## What cannot cross bundle ids

- **macOS privacy grants** (Accessibility, Input Monitoring, Screen Recording, Microphone, Camera,
  Contacts, Calendars, Reminders, Automation) belong to a bundle id and cannot move to
  `de.netcee.larchcast.app`. The summary lists the grants to redial, and Larchcast asks when a
  feature first needs one.
- **Keychain items** (AI provider keys, custom AI headers, MCP secrets, installed AI environment)
  belong to the old signing team and cannot be read across teams. The summary lists the kinds the
  old configuration used for a one-step re-entry; Larchcast never reads another app's Keychain
  items.
- **Command-running deep links and app-local file or sync preferences** (`allowedDeepLinks`,
  `settingsFileEnabled`, iCloud Sync choices) stay with the old app; the summary names skipped deep
  links, and the rest can be set in Larchcast directly.
- **The login item** belongs to the old app's registration; turn on Launch at login once in Larchcast.

## Manual import

The **Settings → Import** pane separates each source:

- **Tinycast, Alfred & Pipcast and automatic discovery**: **Re-run migration** repeats discovery
  and the summary at any time.
- **Raycast Export**: pick a `.rayconfig` file; it asks once for the passphrase. Originals stay
  untouched. Automatic migration also reads the newest export when it finds one.
- **Backup**: **Import Backup** restores a `.larchcast` backup with independently selectable categories.
- **Built Raycast extensions** (`Settings → Extensions`): import the built extensions you want.
  Automatic migration adopts old extension data through the channel the selected extension code
  uses, re-checks it after staging, and rolls back when the store belongs to another channel.
- **Alfred and Pipcast**: automatic migration reads them; there is no separate manual picker yet.

## Verification

`Tests/LarchcastTests/Migration/MigrationTests.swift` builds disposable Tinycast, Pipcast, Raycast,
Alfred and backup fixtures and asserts: every source is discovered, originals are byte-for-byte and
permission-preserved, conflicts are reported and first source wins, capability switches need the
confirmation, the marker runs once and can be cleared for a re-run, and extension data adoption
never overwrites local changes. `MigrationTests+Preferences.swift` covers a preferences plist
without any `settings.json`, every extra preference key, window libraries, the new confirmation
gates and merging both live files. The Raycast `.rayconfig` fixture is sealed in-process; no real
export or user data is committed.

Privacy details are in [`PRIVACY.md`](../PRIVACY.md).
