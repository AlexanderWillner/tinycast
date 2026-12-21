# Issue seeds for the porting work queue

These files are ready-to-create issues for the work audited from the pre-migration
Larchcast branches and the upstream Tinycast PRs listed in [`docs/PROVENANCE.md`](../../docs/PROVENANCE.md).

Each `.md` file has YAML-style front matter with `title` and `labels`, followed by the issue body.
Credit and source links match [`docs/PROVENANCE.md`](../../docs/PROVENANCE.md); the contact for
credit changes is recorded there.

```sh
# List what would be created, and validate labels and titles
node Scripts/seed-issues.js --dry-run

# Create issues once the repository exists (idempotent by exact title)
node Scripts/seed-issues.js --apply --repo larchcast/larchcast
```

Anyone can open or edit an issue; these seeds are only a starting queue, not a gate. Every issue
uses labels from [`.github/labels.json`](../labels.json) and stays open until a maintainer triages
it; nothing auto-closes.
