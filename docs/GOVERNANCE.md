# Governance

Larchcast is an open-source fork of Tinycast v0.22.0, licensed under AGPL-3.0-or-later. The project
is open to everyone: you do not need an invitation, a vouch, a prior issue or a maintainer's approval
to take part.

## Open participation rules

- **Issues are open to everyone.** Anyone can open an issue with the forms under
  [`.github/ISSUE_TEMPLATE/`](../.github/ISSUE_TEMPLATE/) or with a blank issue. There is no
  maintainer-only issue form and no pre-approved issue gate.
- **Pull requests are open to everyone.** Anyone may open a PR from a fork or a branch. No vouch
  request, no approved issue and no "ask before you start" step exists. A PR may link an issue with
  `Closes #N` when one exists, but it does not need one. Bug fixes, tests, docs, compatibility
  fixes and small features are welcome unsolicited.
- **Discussions are enabled** for questions, ideas, general chat and issue triage. Issue forms and
  Discussions both stay available; neither is a gate for the other.
- **No auto-close.** Nothing closes an issue or PR automatically for age, missing templates,
  missing links or inactivity. Maintainers decide what to close and say why in the thread.
- **No AI co-author ban.** `Co-authored-by:` trailers naming an AI tool are allowed. AI help is
  disclosed in the PR template, and a human must understand and stand behind every line. See
  [`CONTRIBUTING.md#ai-help`](../CONTRIBUTING.md#ai-help).
- **No CLA.** Contributions are accepted under the Developer Certificate of Origin (DCO,
  `Signed-off-by` on every commit) and licensed inbound as outbound under AGPL-3.0-or-later. The
  upstream Tinycast contributor agreement stays for attribution only and does not apply.
- **Spam and abuse** are handled under [`CODE_OF_CONDUCT.md`](../CODE_OF_CONDUCT.md), never by
  silently closing on-topic work because of a process step.

## How a change lands

1. **Open an issue or a PR.** Either order works; a PR without an issue is fine.
2. **CI gates it.** Once the CI part lands, every PR runs lint, the JS fixtures, the Swift test
   suite, the runtime and branding guards, the preflight checks and a DCO sign-off check. A failing
   check is a bug to fix or discuss, not an automatic close.
3. **The advisory AI reviewer comments.** CodeRabbit's free open-source plan reviews pull
   requests using [`.coderabbit.yaml`](../.coderabbit.yaml), with no self-hosted workflow and no model
   key secret. It comments only: it cannot approve, merge, push commits, close anything or resolve
   threads; see [`docs/AI-REVIEW.md`](AI-REVIEW.md).
4. **Maintainers review and merge.** Pull requests are squash-merged; branch protection does not
   require an approving or code-owner review (see [`CODEOWNERS`](../.github/CODEOWNERS) and
   [`MAINTAINERS.md`](../MAINTAINERS.md)).

## Roles

- **Contributors** open issues, discussions and PRs and own their changes through review.
- **Maintainers** are the members of the Larchcast maintainers group listed in
  [`MAINTAINERS.md`](../MAINTAINERS.md) and [`.github/CODEOWNERS`](../.github/CODEOWNERS).
  Maintainers have write access and decide merges, releases, security reports and conduct
  enforcement.
- **The AI reviewer** is CodeRabbit, a tool, not a maintainer. Its comments are suggestions; a
  maintainer reads them and decides. Configuration limits and the installation step are in
  [`docs/AI-REVIEW.md`](AI-REVIEW.md).
- **The lead maintainer** breaks a tie between maintainers when consensus does not settle a
  decision, and administers the repository and release secrets.

## Decisions and changes to governance

- Maintainers decide by consensus, with the lead maintainer breaking a tie. Decisions are recorded
  in the relevant issue, PR or release notes so anyone can read why.
- Anyone can propose a change to this document, [`MAINTAINERS.md`](../MAINTAINERS.md),
  [`.github/CODEOWNERS`](../.github/CODEOWNERS) or the repository settings manifest with a PR.
  Maintainers review governance changes.
- A maintainer can be added or removed by a pull request approved by the maintainers; the list
  always names the Larchcast maintainers group.
- Security reports follow [`SECURITY.md`](../SECURITY.md), not the public tracker.
- Code credit, upstream attribution and ported PR provenance live in
  [`docs/PROVENANCE.md`](PROVENANCE.md).

## Repository settings

The desired GitHub repository settings live in [`.github/repository-settings.json`](../.github/repository-settings.json):

- `main` is the default branch, protected and linear; issues, discussions and forking are on;
- squash merges are allowed, merge commits and rebase merges are off;
- auto-merge may be enabled, branches delete on merge, and web commits should be signed off;
- branch protection requires a pull request and conversation resolution, does not require an
  approving or code-owner review, and forbids force pushes and branch deletion;
- there is no stale bot, auto-close app or AI co-author blocking workflow.

Labels are listed in [`.github/labels.json`](../.github/labels.json). `Scripts/check-governance.js`
verifies the local open-governance files and workflows. `node Scripts/repo-settings.js verify --repo
larchcast/larchcast` compares the live repository, branch protection, labels and discussion
settings against the manifest through the GitHub API; `--apply` applies them after the repository
is created. Discussion categories are listed in the manifest and matched by the templates under
[`.github/DISCUSSION_TEMPLATE/`](../.github/DISCUSSION_TEMPLATE/).

## Work queue

The porting work queue seeded from the pre-migration Larchcast branches and the upstream Tinycast
PRs is stored as ready-to-create issue files in [`.github/issue-seeds/`](../.github/issue-seeds/). `node Scripts/seed-issues.js --dry-run` lists them and
`node Scripts/seed-issues.js --repo larchcast/larchcast` creates them with `gh issue create` once
the repository exists. Provenance and credit for each source are in
[`docs/PROVENANCE.md`](PROVENANCE.md).

## Moderation

Maintainers apply the [Code of Conduct](../CODE_OF_CONDUCT.md) to issues, discussions, pull
requests, reviews and commits. Moderation removes spam or abusive content and states the reason;
it does not reject on-topic work for lacking a prior issue or for disclosing AI help.
