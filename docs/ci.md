# CI and guards

Every pull request and push to `main` runs the gates below on GitHub Actions. Version tags pushed
directly trigger the tag jobs, while `release.yml` runs the same release checks itself before
building because `GITHUB_TOKEN`-created tags do not fire push workflows. The workflows share the
local scripts in [`Scripts/`](../Scripts), so a failure can be reproduced on a developer Mac with
the same commands.

## Workflows

| Workflow | Triggers | What it runs |
| -------- | -------- | ------------ |
| [`ci.yml`](../.github/workflows/ci.yml) | `pull_request` to `main` (opened, synchronized, reopened, labeled, unlabeled), push to `main`, tags `v*`, manual | Guards, lint, JS fixtures, Swift tests and Debug and Release builds on trusted pushes or dispatch, and release checks on `v*` tags |
| [`preflight.yml`](../.github/workflows/preflight.yml) | `pull_request` to `main`, push to `main`, tags `v*`, manual | `Scripts/preflight.sh` |
| [`dco.yml`](../.github/workflows/dco.yml) | `pull_request` opened, synchronized, reopened, edited | `Signed-off-by` check over the pull request commits through the API |
| [`release.yml`](../.github/workflows/release.yml) | manual dispatch | Release checks, then a signed and notarized release; secrets live only in its `release` environment |

`ci.yml` jobs:

- **Guards** (`ubuntu-latest`): `check-raycast-runtime.sh`, `check-branding.sh`, `check-appstore.sh`
  and `check-workflows.sh`. A pull request labelled `upstream-sync` also runs
  `check-upstream-sync.sh --approved` against its base and head commits; adding or removing the label
  re-runs CI.
- **Lint** (`macos-26` hosted image): `Scripts/lint.sh`, with full history for the migration check.
- **JS fixtures** (`ubuntu-latest`): Node 24 and pnpm 10; `pnpm install --frozen-lockfile` in
  `Scripts/raycast-runtime`, then `node fixtures.mjs`, `node modules-fixtures.mjs` and
  `node oauth-fixtures.mjs`.
- **Swift tests** (`larchcast-macos-26`): `Scripts/select-xcode.sh`, then `xcodebuild test` for the
  `Larchcast` scheme. Runs only on trusted `push` events (to `main` or a `v*` tag) and
  maintainer-dispatched `workflow_dispatch` runs; `pull_request` runs skip it.
- **Builds** (`larchcast-macos-26`): Debug and Release `xcodebuild build` with
  `CODE_SIGNING_ALLOWED=NO`, so no signing identity or secret is needed. Restricted to the same
  trusted pushes and `workflow_dispatch` runs as Swift tests.
- **Release checks** (`ubuntu-latest`): tag shape (`vX.Y.Z` or `vX.Y.Z-beta.N`),
  `Scripts/check-migrations.sh`, the runtime, branding and App Store guards, and `Scripts/preflight.sh`.
  They run in `ci.yml` for pushed `v*` tags and in `release.yml` before the build on a dispatch.

All workflow actions are pinned to full 40-character commit SHAs. `Scripts/check-workflows.sh`
enforces the pin and also fails when a workflow triggered by `pull_request` references a
`secrets.` expression, when a `pull_request_target` workflow checks out code, or when a
`pull_request` workflow runs a self-hosted job without a trusted `push` or `workflow_dispatch`
guard. Repository Actions settings require maintainer approval before workflow runs from all
outside collaborators start, so fork pull requests wait for a maintainer's approval. That approval
is a gate, not a boundary: because a pull request controls its workflow files, review workflow
changes before approving them. Fork pull request jobs receive no repository secrets and run no
untrusted checkout in a trusted context, and the guard keeps `swift-tests` and `builds` off
`pull_request` runs. The release workflow keeps its signing, notarization and update-key secrets in
the `release` environment, which deploys from `main` only.

## Runner for Swift tests and builds

The Swift jobs need macOS 26 and a released Xcode 27. Checked on 2026-12-19:

- GitHub's hosted `macos-26` image (`20261208.0923.1`) provides Xcode 26.0.1 through 26.6 (26.6 is
  the default); it does **not** provide Xcode 27.
- GitHub's hosted `xcode-27` image provides Xcode 27 but runs on macOS 27, not macOS 26.

The hosted images therefore do not offer macOS 26 with Xcode 27, so `ci.yml` requests the self-hosted
runner label `larchcast-macos-26` for `swift-tests` and `builds`. Provision one Apple silicon runner
for the repository:

1. Use a Mac running macOS 26.x with disk space for Xcode and DerivedData.
2. Install a released Xcode 27.x under `/Applications` (for example `Xcode_27.app` or
   `Xcode_27.3.app`). [`Scripts/select-xcode.sh`](../Scripts/select-xcode.sh) finds the newest
   `Xcode_27*.app`, exports `DEVELOPER_DIR` and fails unless `xcodebuild -version` reports Xcode 27.x.
3. Create the `Larchcast Self-Signed` code-signing identity once
   ([signing.md](signing.md#1-create-the-larchcast-self-signed-identity-once)). The Swift test host is
   a Debug app signed with that identity; no Developer ID or release secret is used.
4. Register the machine as a self-hosted runner for this repository and give it the label
   `larchcast-macos-26` alongside the default self-hosted labels.
5. Keep the runner's login keychain unlocked for the runner user so `codesign` and the Swift tests can
   use the identity.

`swift-tests` and `builds` run only on trusted `push` events and maintainer-dispatched
`workflow_dispatch` runs, never on `pull_request`. Because a fork pull request controls its
workflow files, repository Actions settings also require maintainer approval for workflow runs from
all outside collaborators (`all_external_contributors` in
[`.github/repository-settings.json`](../.github/repository-settings.json)); this gate keeps
untrusted fork runs from starting automatically on the signing Mac while keeping the macOS 26
runner. To get Swift CI for a branch, a maintainer dispatches the **CI** workflow on that branch.

The hosted `lint` job uses the `macos-26` image's preinstalled SwiftLint and Node. The Linux jobs use
Node 24 through `actions/setup-node`.

## Guards

| Script | Rejects |
| ------ | ------- |
| [`Scripts/check-raycast-runtime.sh`](../Scripts/check-raycast-runtime.sh) | Missing Raycast runtime or extension-host files, missing runtime markers (URL schemes, JavaScriptCore host, generated runtime), `LegacyExtension*` files or cleanup code and migrations, upstream removal or cleanup commits (#2143, #2144), and upstream identity inside the runtime or extension host outside attribution |
| [`Scripts/check-branding.sh`](../Scripts/check-branding.sh) | Missing AGPL notices, upstream identity or services, upstream provisioning profiles, upstream update key, disabled fork switches turned on, App Store or payment references, upstream-named paths |
| [`Scripts/check-appstore.sh`](../Scripts/check-appstore.sh) | StoreKit or in-app purchase symbols, payment code, App Store target or export configuration, App Store entitlements, `.storekit` configuration files, provisioning profiles |
| [`Scripts/check-workflows.sh`](../Scripts/check-workflows.sh) | Unpinned or tag-referenced action `uses:` lines, secrets in `pull_request` workflows, checkout in `pull_request_target` workflows, self-hosted jobs in `pull_request` workflows without a trusted `push` or `workflow_dispatch` guard, missing required workflows |
| [`Scripts/check-upstream-sync.sh`](../Scripts/check-upstream-sync.sh) | Unapproved upstream syncs, any change under `Scripts/raycast-runtime/`, `Larchcast/Features/Extensions/` or the generated runtime, commits or files for #2143/#2144 removal or legacy cleanup |
| [`Scripts/preflight.sh`](../Scripts/preflight.sh) | Missing attribution files or AGPL bundling, stale copyright year, broken relative Markdown links, missing privacy usage descriptions or analytics destinations, missing icon assets, missing release-notes wiring, and once `website/` has built HTML: a missing privacy page, stale year, external CDN or analytics or cookies |

`Scripts/check-raycast-runtime.sh` reads the full git history to check commit messages; it fails on
a shallow clone, so checkouts that run it use `fetch-depth: 0`.

`Scripts/check-upstream-sync.sh` reads a commit range and requires approval:

```sh
./Scripts/check-upstream-sync.sh --approved origin/main HEAD
```

Without `--approved` (or `UPSTREAM_SYNC_APPROVED=1`) it fails. With approval it passes only when every
changed path stays outside the extension runtime and host, and no commit or file mentions #2143/#2144
or removes legacy Raycast data. In CI the pull request label `upstream-sync` is the approval, and a
label change re-runs `ci.yml` so it takes effect without pushing a commit.

## DCO

Every pull request commit needs a `Signed-off-by: Your Name <you@example.com>` line whose email
matches the commit author's email. `dco.yml` reads the commit messages from the GitHub API with
read-only permissions and never checks out the pull request branch, so no contributor code runs in
that workflow. Locally, use `git commit -s` or `git rebase --signoff`.

## Local equivalents

```sh
./Scripts/preflight.sh
./Scripts/check-raycast-runtime.sh
./Scripts/check-branding.sh
./Scripts/check-appstore.sh
./Scripts/check-workflows.sh
./Scripts/check-upstream-sync.sh --approved <base> <head>
```
