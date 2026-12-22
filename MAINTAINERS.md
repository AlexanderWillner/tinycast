# Maintainers

Larchcast is maintained by the Larchcast maintainers, contributors with write access to the
repository who decide merges. Contributors do not need a maintainer's permission to open an issue,
start a discussion or open a pull request.

| Maintainer group | GitHub | Focus |
| ---------------- | ------ | ----- |
| Larchcast maintainers | [larchcast/maintainers](https://github.com/orgs/larchcast/teams/maintainers) | Maintainer; release signing and notarization, security reports, repository administration, website releases |

The maintainer group is listed in [`.github/CODEOWNERS`](.github/CODEOWNERS). The file is the
authoritative list of code owners for runtime, workflow, release and migration paths.

## What maintainers do

- Review pull requests and decide merges. Pull requests are squash-merged; branch protection does
  not require an approving or code-owner review.
- Keep `main` building and tested, and run the release process in [`docs/release.md`](docs/release.md).
- Enforce the [Code of Conduct](CODE_OF_CONDUCT.md) and handle private reports under
  [`SECURITY.md`](SECURITY.md).
- Triage issues and discussions. Triage is not a gate: an unsolicited issue or PR stays open until a
  maintainer reviews it or a reason is written in the thread. There is no auto-close.
- Keep contributor credit and upstream attribution accurate in [`docs/PROVENANCE.md`](docs/PROVENANCE.md).

## Decisions

- Maintainers decide by consensus and break any tie in project decisions.
- The advisory AI reviewer (CodeRabbit, configured by [`.coderabbit.yaml`](.coderabbit.yaml) and
  documented in [`docs/AI-REVIEW.md`](docs/AI-REVIEW.md)) comments on pull requests. It never
  approves, merges, pushes commits, closes anything or resolves threads, and a maintainer makes
  every merge decision.
- Merges are recorded in the open so anyone can review the result.
- PRs are squash-merged. `main` is protected and linear; direct pushes are reserved for release
  recovery by a maintainer.
- A new maintainer is added by a pull request that names them; a maintainer who steps down is
  removed by a pull request.
- Changes to this file, [`docs/GOVERNANCE.md`](docs/GOVERNANCE.md) and
  [`.github/CODEOWNERS`](.github/CODEOWNERS) are made by pull request.
- Private matters can be sent through [GitHub Security Advisories](https://github.com/larchcast/larchcast/security/advisories/new).
