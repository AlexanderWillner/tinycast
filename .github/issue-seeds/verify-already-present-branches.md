---
title: "Verify dictation live insertion, digit address rows and issue-1389 branches"
labels: ["ported", "compatibility"]
---
## Source and credit

- `feat/dictation-live-insertion` (`cabb780`)
- `rfc/address-row-by-digit` (`048c85d`)
- `fix/issue-1389` (`2dbc9af`)
- Plan part: 8 (verify and skip)

## Work

Live insertion, digit address rows and the fstat read fix are present in v0.22.0. Verify each with a
focused check, skip it if already present, and record the evidence in `docs/PORTING.md`. Credit
Larchcast contributors for any piece that is not already present and gets ported.

## Done when

All three branches have a recorded verdict with evidence; no duplicate code is ported.
