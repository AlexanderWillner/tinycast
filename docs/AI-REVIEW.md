# AI pull request review

Larchcast uses **CodeRabbit** on its free open-source plan to leave advisory review comments on pull
requests in the public [`larchcast/larchcast`](https://github.com/larchcast/larchcast) repository.
CodeRabbit is a hosted GitHub App and reviews through GitHub's pull request and check APIs. This
repository adds no self-hosted reviewer workflow, no PR-Agent or Qodo installation and no
`LLM_API_KEY` or other model secret. The whole repository configuration is
[`.coderabbit.yaml`](../.coderabbit.yaml); if the GitHub App is not installed, that file does
nothing.

## Free open-source plan

The public repository qualifies for [CodeRabbit for open source](https://www.coderabbit.ai/oss),
which gives unlimited public repositories the former Team features without a paid subscription or
credit card. The [plan comparison](https://docs.coderabbit.ai/management/plans#rate-limits) and
[review rate limits](https://docs.coderabbit.ai/management/rate-limits) list the current limits:

| Resource             | Open-source plan                                                                                       |
| -------------------- | ------------------------------------------------------------------------------------------------------ |
| Pull request reviews | 1–10 per developer per hour; scoped per repository and varied by stars and community popularity        |
| Files per review     | 100–300, varied by project community and popularity                                                    |
| IDE reviews          | 1 per developer per hour                                                                               |
| CLI reviews          | 3 per developer per hour                                                                               |
| Pull request chat    | 25 messages per developer per hour                                                                     |
| Small repositories   | Under 10 stars, an open-source review can need a manual trigger from CodeRabbit's comment or command   |

For comparison, the separate Free plan for non-public work allows 1 summary-only pull request review
per developer per hour, 3 IDE and 3 CLI reviews, 150 files per review and no pull request chat.
Larchcast does not rely on that plan. The free open-source plan needs no payment method, billing
setup or repository secret.

Every pull request event CodeRabbit evaluates can use one included review: opening a pull request,
a reviewed push, a force-push, rebase or reopen, marking a draft ready, editing a file in the web
interface, GitHub's **Update branch** or **Resolve conflicts** button, or posting
`@coderabbitai review` or `@coderabbitai full review`. Pushing several commits together counts as
one review. The configuration reduces use by skipping drafts and `WIP` or `Draft` titles, pausing
incremental reviews after 2 reviewed pushes, excluding generated and binary assets through
`path_filters`, and leaving issue enrichment and planning off. The limits and included features can
change; the linked CodeRabbit pages are authoritative.

## Configuration

[`.coderabbit.yaml`](../.coderabbit.yaml) is V2 configuration at the repository root: it has no
`version` key and starts with the schema comment for
[`schema.v2.json`](https://coderabbit.ai/integrations/schema.v2.json). Edit it by pull request and
validate it against that schema. On a same-repository branch CodeRabbit reads the file the pull
request adds; fork pull requests read the file from the base branch.

| Area             | Setting in `.coderabbit.yaml`                                                                    |
| ---------------- | ------------------------------------------------------------------------------------------------ |
| Language         | `language: en-US`, `early_access: false`, `enable_free_tier: true`                              |
| Automatic review | `reviews.auto_review.enabled: true`, non-drafts only, incremental on push, pause after 2 pushes  |
| Skipped titles   | `ignore_title_keywords: [WIP, Draft]`                                                            |
| Output           | High-level summary and walkthrough, no poem, sequence diagram, review effort or fortune          |
| Review style     | `reviews.profile: chill`, path instructions for Model files, Swift, JavaScript, `.github` and docs |
| Excluded paths   | `Brand/**`, emoji keyword resources, the generated Raycast runtime and `**/*.generated.swift`    |
| Knowledge base   | `AGENTS.md`, `docs/standards.md`, `docs/testing.md` and `docs/GOVERNANCE.md` as code guidelines   |
| Privacy controls | `disable_cache: true`; web search off; learnings, issues and pull requests limited to this repo; MCP, Jira and Linear disabled; automatic linking disabled |
| Issues           | `issue_enrichment.auto_enrich.enabled: false`, `planning.enabled: false`, no automatic labels    |

Review comments come from the `coderabbitai[bot]` account. Ask it to show the effective settings by
commenting `@coderabbitai configuration` on a pull request. `@coderabbitai review` reviews new
commits, `@coderabbitai full review` reviews the whole pull request again, and `@coderabbitai pause`
and `@coderabbitai resume` control automatic reviews. A repository under 10 stars can need the
manual trigger in CodeRabbit's status comment or one of those review commands. These commands draw
from the same review allowance; see
[review commands](https://docs.coderabbit.ai/reference/review-commands).

## Advisory-only behavior

The reviewer is a suggestion tool, not a maintainer. Larchcast's rule is comments only: it never
approves, merges, pushes commits, closes pull requests or resolves review threads. Maintainers make
every merge decision, and branch protection does not require an approving review, a code-owner
review or a CodeRabbit check.

The configuration enforces that posture where CodeRabbit exposes a setting:

- `reviews.auto_approvals.enabled: false` and `allow_author_approval: false` turn off automatic
  approvals and prevent pull request authors from using top-level `@coderabbitai approve` or
  `@coderabbitai resolve` commands on their own pull requests.
- Every finishing touch that can commit to a branch or open a pull request is disabled:
  `finishing_touches.autofix`, `fix_ci`, `resolve_merge_conflict`, `simplify` and `unit_tests`.
- `auto_apply_labels`, `auto_assign_reviewers`, `suggested_labels` and `suggested_reviewers` are
  off, so it neither changes labels nor assigns reviewers.
- `review_progress`, `commit_status` and `fail_commit_status` are off, so it posts comments and no
  `CodeRabbit` check run or commit status that could be required to merge.
- Pre-merge checks are `warning` only, and `disable_cache: true` keeps its review cache off.

Some platform behaviors and commands are outside what YAML can remove. With Automatic Approvals
off, a maintainer posting `@coderabbitai approve` resolves CodeRabbit threads without approving,
and `@coderabbitai resolve` resolves CodeRabbit threads; a pull request author can still resolve
one CodeRabbit thread by replying `@coderabbitai resolve` inside that thread even with
`allow_author_approval: false`, although top-level author commands are blocked. Neither is part of
Larchcast's workflow, and maintainers resolve discussions themselves. Users with write access can
also post commands that change the pull request despite the finishing-touch settings:
`@coderabbitai local commit` commits a proposed change to the branch and
`@coderabbitai emit path instructions` opens a pull request that edits `.coderabbit.yaml`.
Larchcast does not use those commands either; the configuration turns off only the automatic
paths. Also, when a later push appears to fix a finding, CodeRabbit's hosted service can mark its
own thread **Addressed in commit** by itself; see
[what happens after a push](https://docs.coderabbit.ai/guides/code-review-overview#what-happens-to-review-comments-after-a-push).
That is the bot closing its own comment, not an approval, merge or maintainer decision. Review
approvals and merges stay with people.

## Installation (repository owner)

Installing the CodeRabbit GitHub App is a one-time step for a GitHub account with **organization
owner** permission on the `larchcast` GitHub organization. It is the only step that cannot be done
from a pull request. An organization owner installs it once; check **GitHub → larchcast organization
→ Settings → Applications → Installed GitHub Apps** or the repository's checks for the current
installation.

1. Sign in at [app.coderabbit.ai/login](https://app.coderabbit.ai/login) with GitHub and authorize
   `coderabbitai`. Organization access needs the organization-owner role.
2. Choose the `larchcast` organization and grant the CodeRabbit GitHub App access to
   `larchcast/larchcast` (selected repository or all repositories). The public repository is
   enrolled in the free open-source plan automatically; do not start a paid trial or add a card.
3. Complete **Install & Authorize** (or **Save** for an existing installation). Confirm the
   installation under GitHub organization **Settings → Applications → Installed GitHub Apps** and
   that **Repository access** includes `larchcast/larchcast`. See
   [CodeRabbit's GitHub setup guide](https://docs.coderabbit.ai/platforms/github-com).
4. Open a scratch pull request from a branch in this repository, using `.coderabbit.yaml` on that
   branch. If the repository has under 10 stars, comment `@coderabbitai review` (or choose
   **Trigger review** in its status comment). Verify that `coderabbitai[bot]` comments or writes a
   walkthrough, that `@coderabbitai configuration` shows the settings above, and that it submits no
   approval, pushes no commit, merges nothing and leaves threads open. Close the scratch pull
   request and delete its branch when finished.

The GitHub App asks for read-and-write repository permissions for checks, contents, issues, pull
requests, statuses and workflows, plus read-only actions, discussions, members and metadata; that is
what lets it publish review comments and check information. This repository's configuration turns
off the automatic features that write code and its finishing touches, and no key or secret is
supplied to the app; explicit commands such as `@coderabbitai local commit` and
`@coderabbitai emit path instructions` can still write and are not used here. Code review content
is processed by CodeRabbit's hosted service under its own privacy terms; do not put credentials in
pull requests, issues or review comments, and keep private material out of this public repository.
CodeRabbit can resolve addressed threads on a later push as noted above.

To remove the reviewer, uninstall the app from the organization. There is no repository secret to
rotate and `.coderabbit.yaml` simply stops having an effect.

## Troubleshooting

- **No comment after a push:** confirm the app is installed with access to this repository, the
  pull request is not a draft and its title is not `WIP` or `Draft`, and the review allowance is not
  exhausted. Repositories under 10 stars can wait for the manual trigger; use
  `@coderabbitai review`.
- **Rate limited:** CodeRabbit comments that the review is rate limited and may do so without a
  blocking check. Wait for the allowance to refill or review in a smaller PR; the rate-limit page
  above lists the windows.
- **Configuration warning:** check the pull request summary for a parsing or schema warning,
  validate the file against `schema.v2.json`, and use `@coderabbitai configuration` to see which
  settings CodeRabbit resolved.
- **No token or secret:** none is needed. Do not add `LLM_API_KEY`, a PR-Agent workflow or another
  model key for this reviewer.

## Related documentation

- [Governance](GOVERNANCE.md) and [maintainers](../MAINTAINERS.md) describe review and merge rules.
- [Contributing](../CONTRIBUTING.md) describes the DCO sign-off, AI help disclosure and PR checks.
- [Testing](testing.md) is the definition of done for code and documentation changes.
- [Release](release.md) covers the release workflow and Homebrew casks.
