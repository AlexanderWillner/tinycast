# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Stable Homebrew cask `larchcast` is available from the `larchcast/larchcast` tap; Homebrew 6 and
  later require `brew trust larchcast/larchcast` after tapping. A `larchcast@beta` cask follows the
  first beta release.
- Store-installed Raycast extensions can update automatically in the background when
  "Automatically update extensions" is enabled in Settings › Extensions.
- Dictation can show a live transcript preview in its floating panel while recording.
- Dictation can clean up transcripts with the default or a chosen AI model at Light or Medium
  strength, streaming the result into the panel preview.
- Compact Mode can show launcher widgets below the search field when search is empty; enable
  **Show Widgets in Compact Mode** in Settings › Widgets.
- The AI connection editor lets you browse every model the provider returns, with a scrollable list
  and available/matching counts.

### Changed

- Empty launcher widgets show clearer status prompts with the widget icon in the corner.
- Microphone mute commands show their state in the volume HUD instead of the message pill.

- Debug builds share the installed app's `app.larchcast` bundle ID, data and login item, and carry
  `LarchcastReleaseChannel=development` so they never update; EndToEnd UI tests keep their own isolated
  `app.larchcast.dev.e2e` identity.

### Fixed

- Clipboard History keeps all-digit six-digit codes such as `645075` as plain text; only hex
  codes containing a letter may omit `#`.
- Palette search text stays level when focus moves between the search field and inline arguments.
- AI cleanup no longer runs while Insert while recording is enabled, and falls back to the raw
  transcript when a cleanup response is cut off, filtered or refused, or the final transcription
  fails after live preview.
- Debug builds do not consume the release updater's one-time install report, and `settings.json`
  imports cannot enable dictation cleanup.
- A streamed AI Chat refusal stays visible as a failed reply and is not sent back as assistant
  context.
