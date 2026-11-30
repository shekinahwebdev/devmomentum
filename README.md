<p align="center">
  <img src="Resources/Branding/DevMomentumLogo.png" alt="DevMomentum" width="96">
</p>

# DevMomentum

Build consistently. Grow intentionally.

DevMomentum is a native macOS application for personal engineering accountability. It keeps GitHub-counted work, projects, learning, goals, and focus challenges on this Mac.

<img src="Documentation/screenshots/overview.png" alt="DevMomentum Overview" width="720">

## Overview

An engineer who already has repositories, projects, and a learning roadmap should not have to start those records from zero. DevMomentum records what is already underway, then keeps new work separate from that baseline.

The application is local-first. It has no backend, no subscription, and no language-model API. GitHub is optional. When it is connected, DevMomentum sends read requests only and stores the credential in the Keychain.

## Problem

Personal engineering work is split across GitHub, local projects, study notes, and goals. Contribution counts, commits, pull requests, reviews, and unpushed local work are not the same thing, and a failed sync is not the same as a day with no work. DevMomentum keeps those sources distinct and shows them in one workspace.

## Implemented features

Version 0.3.0 includes:

- A five-step introduction that can be finished with or without GitHub
- GitHub device-flow sign-in, with a personal access token as the narrower option
- Contribution sync and a heatmap, including the previous calendar year when GitHub returns it
- A cache that stays in place when a later sync fails
- Overview, contributions, goals, analytics, and activity history
- Projects that can be created, imported from repositories the current credential can already read, or registered with progress that already exists
- A project workspace for milestones, linked repositories, recorded work, and settings
- Learning tracks from a new curriculum, an editable template, an imported roadmap, or topics already completed
- Study sessions and one persistent focus timer
- December 2026 and 2027 challenge plans that start only after approval, with 2027 activation refused before 1 January 2027
- Reminders for commits, learning, projects, deadlines, goals, and challenges, including quiet hours, rest days, and snooze
- Read-only inspection of a local Git folder the user selects
- A menu bar status item and a local data export that omits the GitHub credential

Baseline project and learning progress is stored separately from sessions and challenge counts. It does not become current challenge activity.

## Architecture

The Swift package has two targets:

- `DevMomentumCore` holds domain rules, the GitHub client, and persistence types. It does not import SwiftUI.
- `DevMomentum` is the SwiftUI application.

`Scripts/run.sh` wraps the release binary in `DevMomentum.app` and ad-hoc signs it. That bundle is what the Keychain, notifications, and login item address. `Package.swift` does not generate an Xcode project.

```text
SwiftUI views
    → AppModel
        → GitHubClient
        → Keychain
        → SwiftData store
        → notification and goal rules
```

Projects, learning tracks, goals, and challenges are JSON documents in the local store. The store file is `~/Library/Application Support/DevMomentum/DevMomentum.store`.

More detail is in [Architecture](Documentation/ARCHITECTURE.md).

## Technology stack

- Swift 6 and SwiftUI
- SwiftData for the local store
- Swift Charts for contribution charts
- The GitHub REST and GraphQL APIs
- The macOS Keychain, UserNotifications, and `SMAppService`
- Swift Testing
- No third-party packages

## System requirements

- Apple silicon or Intel Mac
- macOS 15 or later
- Xcode 26, or another toolchain that provides Swift 6.0 or later
- Network access only when syncing or signing in to GitHub

The deployment target is macOS 15. The app does not depend on macOS 26-only APIs.

## Local build

```bash
swift test
Scripts/run.sh
```

`swift test` runs the automated suite. It does not use the real store or a GitHub token.

`Scripts/run.sh` builds a release app at `build/DevMomentum.app`, signs it for local use, and opens it. Use that bundle for the Keychain, notifications, and the login item. `swift run` is only a quick look. Those system features are unreliable outside an app bundle.

`build/` and `.build/` are generated and are not part of the repository.

## GitHub authentication

Device flow is the recommended path. DevMomentum does not include an OAuth client ID or a client secret.

1. On GitHub, open Settings → Developer settings → OAuth Apps → New OAuth App.
2. Set the homepage to any URL you control, and set the authorization callback URL to `https://github.com/login/device`.
3. Enable Device Flow and copy the client ID. Leave the client secret out of DevMomentum. The device flow does not use one.
4. In DevMomentum, paste the client ID and choose Connect with GitHub. Copy the code, open the GitHub page, and approve it.
5. Leave private-repository access off unless you accept GitHub’s `repo` scope. That scope can also change repositories. DevMomentum still sends only read requests. For read-only access to chosen repositories, use a fine-grained personal access token with Contents: Read-only, and Issues or Pull requests: Read-only only if you want those titles.

Disconnect removes the Keychain item. Clearing the cache removes stored contribution days, recent activity, and totals. The token stays until you disconnect. Export writes local accountability data and does not include the credential.

See [GitHub integration](Documentation/GITHUB_INTEGRATION.md).

## Privacy and security

- The GitHub token stays in the Keychain under the service `com.devmomentum.github-token`. It is not written into the database, logs, or this repository.
- The default OAuth scope is `read:user`. Private repository access is a separate choice.
- Repository import lists repositories the current credential can already read. It does not clone them and does not request a broader scope by itself.
- Local Git inspection reads a folder the user selects. It does not commit, push, or reset.
- The app is ad-hoc signed and is not sandboxed.
- No analytics SDK is included.

See [Security](Documentation/SECURITY.md).

## Known limitations

- Notifications run only while DevMomentum is open, the Mac is awake, and notification permission has been granted.
- A failed or stale GitHub sync is not treated as zero work. A restricted private count of zero is not “no private work.”
- The activity list is the latest sync sample, not a complete private history.
- Private repositories appear only when the current credential can already read them.
- Historical baseline progress is not verified from GitHub and is not turned into study sessions or challenge completions.
- There is no Developer ID signature, notarization, or public download in this repository.

## Roadmap

- Developer ID signing and a sandbox suitable for distribution
- A per-day public and private contribution split, which the current GitHub response does not provide
- Repository distribution beyond the latest sync sample

The current plan is in [Development plan](Documentation/DEVELOPMENT_PLAN.md). The version history is in [Changelog](CHANGELOG.md). Tests are described in [Testing](Documentation/TESTING.md).

## Documentation

- [Architecture](Documentation/ARCHITECTURE.md)
- [Development plan](Documentation/DEVELOPMENT_PLAN.md)
- [GitHub integration](Documentation/GITHUB_INTEGRATION.md)
- [Security](Documentation/SECURITY.md)
- [Testing](Documentation/TESTING.md)
- [Performance](Documentation/PERFORMANCE.md)
- [Changelog](CHANGELOG.md)
