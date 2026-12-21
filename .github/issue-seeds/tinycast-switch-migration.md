---
title: "Port Pipcast tinycast-switch into automatic migration"
labels: ["ported", "migration"]
---
## Source and credit

- Branch: `feat/tinycast-switch` (`9154061`)
- Plan part: 7 (automatic migration)

## Work

Use the Pipcast `tinycast-switch` branch as an input to the automatic Tinycast and Pipcast migration
reader. It must discover Tinycast and Pipcast settings and backups, preserve originals, report
conflicts and never read another app's Keychain. Credit Larchcast contributors.

## Done when

The migration reader covers Tinycast and Pipcast fixtures, tests prove idempotency and preserved
originals, and the branch is credited in `docs/PROVENANCE.md` and the commit or PR.
