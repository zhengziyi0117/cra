# Maintaining the Cra fork

Keep personal changes on `fork-release` in `zhengziyi0117/cra`. The fork’s `main` branch mirrors `VictorKildahl/cra:main`. **Sync upstream main** fast-forwards that mirror every Monday at 04:17 Asia/Shanghai and can also run on demand. If the histories diverge, inspect the commits before updating the mirror.

## What this fork adds

These are the owner’s requirements. Where they disagree with upstream (CONTRIBUTING.md, Arc parity, a locked test), the fork’s behaviour wins. An upstream merge or a change that touches one keeps it and its tests working. Ask the owner before changing what one of them does.

Everything else, colors included, stays as upstream draws it. Report a difference upstream as an issue, such as a surface that stays dark in Light, instead of changing it here.

### ChatGPT for Cra Max

- **Settings ▸ Max ▸ AI provider** chooses Apple Intelligence (the default, on the Mac) or ChatGPT, signed in with OpenAI’s Sign in with ChatGPT DevKit, with a model and a reasoning-effort picker. Every Max feature runs on the chosen provider: Ask on Page, Instant Links, Tidy Tabs, Tidy Tab Titles, Tidy Downloads, Tidy Group Names, emoji and color for new tab groups, Notify Me and 5-Second Previews.
- This deliberately sets aside CONTRIBUTING.md’s “no cloud AI” and “nothing leaves the Mac” for ChatGPT. Don’t remove it on those grounds.
- The code is in `Sources/Cra/Services/ChatGPTMax.swift`, `Sources/Cra/UI/Settings/MaxPane.swift` and `scripts/chatgpt/helper.mjs`. The app bundles its own Node runtime (`CraMaxNode`, `scripts/package-chatgpt.sh`), so the build needs Node.js 22.12 or later and npm.
- Tests: `scripts/test-chatgpt-max.sh` (`Tests/ChatGPTMaxTests.swift`, `Tests/ChatGPTMaxTests.mjs`).

### Command bar

- Text typed without a scheme is read as Chrome’s omnibox reads it (`TypedURL` in CraCore, after Chromium’s `AutocompleteInput::Parse`).
- Intranet short links with a trailing slash (`git/`, `go/x/`) open on http. A bare `go/standup` opens once its host’s address was entered in the bar before (history’s `typedCount`); until then it is searched.
- IP addresses, addresses with a port, and hosts with no known TLD (`nas.local`) open on http.
- Known TLDs come from IANA’s list in `KnownTLDs.swift`; the refresh steps are in its header.

### Releases and updates

- Builds are for Apple silicon only and not notarized (no Developer ID). Releases are signed with the self-signed certificate “Cra Fork Code Signing” (secrets `MACOS_CERTIFICATE_P12` and `MACOS_CERTIFICATE_PASSWORD`, variable `CRA_SELF_SIGN_IDENTITY`, `CRA_SELF_SIGN_IDENTITY` in `scripts/build.sh`), so macOS knows every update as the same app and keeps its Keychain access (the “Cra Max ChatGPT” item) and privacy permissions. The owner keeps the .p12 in `~/.cra-signing`. A new certificate costs one more Keychain prompt after the update that brings it; don’t set `MACOS_SIGN_IDENTITY` for it, or the release tries to notarize.
- Installed copies update through Sparkle from this fork’s feed: `releases/latest/download/appcast.xml`, or `appcast-stable.xml` for the Stable channel.
- Release and package builds run on GitHub’s `xcode-27` runner, as upstream’s do since 0.1.59: a release (`CRA_RELEASE=1`) needs Xcode 27 to render the Icon Composer icon (`scripts/compile-app-icon.sh`). Don’t build locally; CI builds and packages every change (see Validation). macos-15’s SDK rounds the page window’s corners.
- When GitHub’s arm64 queue cancels a Release job (“not acquired by Runner”), **Retry unplaced release builds** (`.github/workflows/retry-release.yml`) reruns it up to six times. To resume a run after that, run `gh workflow run retry-release.yml -f run_id=<run id>`. The `CRA_ARM_RUNNER` repository variable picks another runner label; it must have Xcode 27 (`xcode-27`, or `xcode-27-xlarge`, which is billed). Set to `macos-26`, the release stops at `compile-app-icon.sh` on Xcode 26.6.

## Before each update

Check the latest published upstream application release. Run these commands from the fork branch in a clean worktree. Exit status 0 on the last command means the release is already included. Status 1 means it needs merging.

```bash
tag=$(gh api repos/VictorKildahl/cra/releases/latest --jq '.tag_name')
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
git fetch --no-tags upstream "refs/tags/$tag" &&
  git merge-base --is-ancestor 'FETCH_HEAD^{commit}' HEAD
```

When updating the fork, manually merge the chosen upstream release into `fork-release` if it is missing. Preserve the fork’s GitHub Actions workflows, Apple silicon packaging, Sparkle update URLs and signing configuration. Resolve source conflicts with the fork’s features in mind.

For an explicitly requested release, run **Publish fork release** on `fork-release`. It tags the selected fork commit using the latest upstream application release in its history, then queues the signed Sparkle update for both channels.

## Validation

Don’t build or package on the Mac. For code, dependency or packaging changes, push a branch and let **Package Cra** (`.github/workflows/package.yml`, on `xcode-27`) run `scripts/build.sh debug && scripts/package.sh`. It runs on pushes and pull requests to `fork-release`. On another branch, run `gh workflow run package.yml --ref <branch>`. A successful package is the routine acceptance check. For documentation-only edits, review the diff. Run additional tests only when the user requests them. Release builds retain their signing and Sparkle archive verification.

## Working notes

- `scripts/scenario.sh` drops everything after `#` on a line, so an `expect-log` can’t contain `#`. Readouts print colors as hex without it.
- After adding a file to `Packages/CraCore`, the app build can miss it because of a stale SwiftPM plan. Delete `build/swiftpm-engine-arm64/debug.yaml` and `build/swiftpm-engine-arm64/arm64-apple-macosx/debug/description.json`, then build again.
- On the owner’s Mac, every scenario reports the performance recorder over its 0.1 % budget. This is not a regression.
- The promises hook checks the committed `HEAD` before a `git push`. Commit `Tests/promises.lock` first, then push in a separate command.
