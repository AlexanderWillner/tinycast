# CI and guards

Every pull request, push to `main` and version tag runs the gates below on GitHub Actions. The
workflows share the local scripts in [`Scripts/`](../Scripts), so a failure can be reproduced on a
developer Mac with the same commands.

## Workflows

| Workflow | Triggers | What it runs |
| -------- | -------- | ------------ |
| [`ci.yml`](../.github/workflows/ci.yml) | `pull_request` to `main`, push to `main`, tags `v*`, manual | Guards, lint, JS fixtures, Swift tests, Debug and Release builds, and release checks on `v*` tags |
| [`preflight.yml`](../.github/workflows/preflight.yml) | `pull_request` to `main`, push to `main`, tags `v*`, manual | `Scripts/preflight.sh` |
| [`dco.yml`](../.github/workflows/dco.yml) | `pull_request` opened, synchronized, reopened, edited | `Signed-off-by` check over the pull request commits through the API |
| [`release.yml`](../.github/workflows/release.yml) | manual dispatch | Signed and notarized release; secrets live only in its `release` environment |

`ci.yml` jobs:

- **Guards** (`ubuntu-latest`): `check-raycast-runtime.sh`, `check-branding.sh`, `check-appstore.sh`
  and `check-workflows.sh`. A pull request labelled `upstream-sync` also runs
  `check-upstream-sync.sh --approved` against its base and head commits.
- **Lint** (`macos-26` hosted image): `Scripts/lint.sh`, with full history for the migration check.
- **JS fixtures** (`ubuntu-latest`): Node 24 and pnpm 10; `pnpm install --frozen-lockfile` in
  `Scripts/raycast-runtime`, then `node fixtures.mjs`, `node modules-fixtures.mjs` and
  `node oauth-fixtures.mjs`.
- **Swift tests** (`larchcast-macos-26`): `Scripts/select-xcode.sh`, then `xcodebuild test` for the
  `Larchcast` scheme.
- **Builds** (`larchcast-macos-26`): Debug and Release `xcodebuild build` with
  `CODE_SIGNING_ALLOWED=NO`, so no signing identity or secret is needed.
- **Release checks** (`ubuntu-latest`, tags `v*`): tag shape (`vX.Y.Z` or `vX.Y.Z-beta.N`),
  `Scripts/check-migrations.sh`, the runtime, branding and App Store guards, and `Scripts/preflight.sh`.

All workflow actions are pinned to full 40-character commit SHAs. `Scripts/check-workflows.sh`
enforces the pin and also fails when a workflow triggered by `pull_request` references a
`secrets.` expression, or when a `pull_request_target` workflow checks out code. Fork pull request
jobs therefore run no repository secrets and no untrusted checkout in a trusted context. The release
workflow keeps its signing, notarization and update-key secrets in the `release` environment, which
deploys from `main` only.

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

The hosted `lint` job uses the `macos-26` image's preinstalled SwiftLint and Node. The Linux jobs use
Node 24 through `actions/setup-node`.

## Guards

| Script | Rejects |
| ------ | ------- |
| [`Scripts/check-raycast-runtime.sh`](../Scripts/check-raycast-runtime.sh) | Missing Raycast runtime or extension-host files, missing runtime markers (URL schemes, JavaScriptCore host, generated runtime), `LegacyExtension*` files or cleanup code and migrations, upstream removal or cleanup commits (#2143, #2144), and upstream identity inside the runtime or extension host outside attribution |
| [`Scripts/check-branding.sh`](../Scripts/check-branding.sh) | Missing AGPL notices, upstream identity or services, upstream provisioning profiles, upstream update key, disabled fork switches turned on, App Store or payment references, upstream-named paths |
| [`Scripts/check-appstore.sh`](../Scripts/check-appstore.sh) | StoreKit or in-app purchase symbols, payment code, App Store target or export configuration, App Store entitlements, `.storekit` configuration files, provisioning profiles |
| [`Scripts/check-workflows.sh`](../Scripts/check-workflows.sh) | Unpinned or tag-referenced action `uses:` lines, secrets in `pull_request` workflows, checkout in `pull_request_target` workflows, missing required workflows |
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
or removes legacy Raycast data. In CI the pull request label `upstream-sync` is the approval.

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
