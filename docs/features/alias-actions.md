# Alias and shortcut actions

A launcher entry's ⌘K menu can edit its alias in place and record its shortcut without leaving the
menu. Both write through `AliasStore` and `HotKeyManager`, the same stores Settings edits, so
Settings, backups and `settings.json` see one change.

## Invariants

- **Only persistent rows.** `AppActionsMenu` adds `InlineEntryEditor.menuItems(for:core:)` for a
  row that can outlive its query; a query-driven command has no stored preference to edit.
- **One editor in `AppCore`.** `InlineEntryEditor` holds which row's alias is being edited and the
  pure `InlineAliasDraft`; there is no singleton. `RootPaletteView.closeMenus` ends the edit when
  the menu closes, and only stops a recording the menu itself started.
- **Return commits, Escape drops.** While an alias is edited every plain key goes to it ahead of
  the menu's own search field; Return commits trimmed text (a blank clears the alias), Escape
  drops the draft, and ⌘/⌃ chords stay with the menu. Printable filtering drops controls, DEL and
  the function-key range.
- **The shortcut box shows the recording state.** Change Shortcut sets `hotKeys.recordingAction`;
  its trailing box draws the binding, or while recording the keys held, the double-press prompt,
  or a refused chord's owner in orange. The menu's clipped window cannot host Settings' callout,
  so `MenuShortcutBox` reads the same `ShortcutCaptureSession` states directly; VoiceOver reads
  the same values.
- **Editing keeps the menu open.** `PopoverMenuItem.keepsMenuOpen` and `PaletteMenuContent.keepsOpen`
  route activation through `RootPaletteView.activateMenuItem` without `closeMenus()`, so the
  alias box can draw its caret and the recorder stays open.
- **Credits.** Ported from Redcast commit `1295b85a` (which credits
  jhasubhash/tinycast@f509d005 and sermelipharo/tinycast-space@f29cad1b) plus `d9f1d56d`; see
  [PROVENANCE.md](../../docs/PROVENANCE.md).

## Files

| File | Holds |
| --- | --- |
| `Model/InlineAliasDraft.swift` | The pure draft: text, backspace, cancel, trimmed commit, printable filter |
| `UI/InlineEntryEditor.swift` | The two menu rows, alias handling and the trailing alias/shortcut boxes |

## Manual sweep

- Press ⌘K on a launcher entry: Change Alias and Change Shortcut appear; pick Change Alias, type
  a new alias, Return commits it and aliases search it; Escape drops the draft.
- Change Alias, clear the text, Return: the alias is removed. With a blank alias the box shows
  Add Alias.
- Change Shortcut, press a free chord: the menu shows its keys and the chord is bound in Settings.
  Press a chord another action owns: the box shows that owner in orange and keeps the old binding.
- Leave the menu while the alias box is active or the recorder is running: the edit and recording
  end.
