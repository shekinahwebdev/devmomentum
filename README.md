<p align="center">
  <img src="Resources/Branding/DevMomentumLogo.png" alt="DevMomentum" width="96">
</p>

<h1 align="center">DevMomentum</h1>

<p align="center"><strong>Build consistently. Grow intentionally.</strong></p>

<p align="center">
  A native macOS application for personal engineering accountability — GitHub contributions, projects, learning, goals, and focus challenges, kept on your Mac.
</p>

---

## Table of contents

1. [Project overview and motivation](#1-project-overview-and-motivation)
2. [Features and screenshots](#2-features-and-screenshots)
3. [System requirements](#3-system-requirements)
4. [Installation for regular users](#4-installation-for-regular-users)
5. [Developer setup](#5-developer-setup)
6. [GitHub authentication](#6-github-authentication)
7. [Directory structure and architecture](#7-directory-structure-and-architecture)
8. [Running automated tests](#8-running-automated-tests)
9. [Troubleshooting](#9-troubleshooting)
10. [Contributing](#10-contributing)
11. [Privacy, security, and local data](#11-privacy-security-and-local-data)
12. [Limitations and roadmap](#12-limitations-and-roadmap)

---

## 1. Project overview and motivation

Engineering work is scattered across GitHub, local repositories, study notes, and goals. Contribution counts, commits, pull requests, reviews, and unpushed local work are not the same thing — and a failed sync is not the same as a quiet day.

**DevMomentum** brings those signals into one **local-first** workspace:

- Record projects and learning journeys **already in progress**, then track **new** work separately from that baseline.
- Optional **GitHub read-only sync** for contribution totals, heatmaps, and recent activity samples.
- **No backend**, **no subscription**, and **no language-model APIs**. Your data stays on the Mac.

**Current release in this repository:** version **0.4.0** (see `scripts/run.sh` / `Info.plist`).

---

## 2. Features and screenshots

### Overview dashboard

Contribution totals, daily momentum, goals, quick focus actions, and GitHub connection status.

<img src="docs/screenshots/overview.png" alt="DevMomentum Overview" width="720">

### Implemented capabilities (0.4.0)

| Area | What you can do |
|------|-----------------|
| **Onboarding** | Five-step introduction; continue with or without GitHub |
| **GitHub** | Device-flow sign-in (recommended) or fine-grained personal access token; read-only API usage |
| **Contributions** | Sync, heatmap, previous calendar year when GitHub returns it; cache survives failed syncs |
| **Overview** | Totals, streak context, study timer entry, dashboard sheets for focus and goals |
| **Projects** | Create, import from repos the token can read, or register existing progress; milestones, linked repos, activity |
| **Learning** | Learning home with primary focus, track cards, topic study workspace, revision queue, study history, curriculum editing |
| **Goals** | Manual and linked progress, calendar-oriented targets |
| **Focus** | One persistent study/focus session; reflections tied to tracks and topics when you choose |
| **Focus Challenge** | Lifecycle (draft → archived), custom checklists, templates, generalized goals; nothing auto-activates ([scoring reference](docs/CHALLENGE_SCORING.md)) |
| **Analytics & history** | Accountability analytics and activity history from synced samples |
| **Reminders** | Commits, learning, projects, deadlines, goals, challenges; quiet hours, rest days, snooze |
| **Local Git** | Read-only inspection of a folder you select (branch, last commit, unpushed hint) |
| **Menu bar** | Status item with contribution context |
| **Settings** | Appearance, sounds, export (no token), cache clear, disconnect |
| **Data** | Baseline project/learning progress stored separately from sessions and challenge counts |

Sounds and branding assets ship inside the release bundle (`Resources/Sounds/`, `Resources/Branding/`).

Additional screenshots can be added under `docs/screenshots/` as the UI grows.

---

## 3. System requirements

| Requirement | Details |
|-------------|---------|
| **Hardware** | Apple silicon or Intel Mac |
| **macOS** | **15.0 or later** (`LSMinimumSystemVersion` / `Package.swift` platform) |
| **Swift** | **6.0+** (`swift-tools-version: 6.0` in `Package.swift`) |
| **Xcode** | A current Xcode or **Command Line Tools** toolchain that provides Swift 6 (for example Xcode 16 or newer; the project is developed on Swift **6.3.x**) |
| **Network** | Optional; required only for GitHub sign-in and sync |
| **Disk** | Small; local store grows with your projects, learning tracks, and sync cache |

DevMomentum does **not** depend on macOS-only APIs above the 15 deployment target.

---

## 4. Installation for regular users

> **There is no signed `.dmg` or notarized download in this repository yet.** Distribution is build-from-source or a copy of `build/DevMomentum.app` from someone who built it.

### If you received `DevMomentum.app`

1. Copy **`DevMomentum.app`** to **Applications** (or run it from the build folder).
2. On first launch, macOS may show a gatekeeper prompt because the app is **ad-hoc signed**, not notarized.
   - **System Settings → Privacy & Security** → allow **DevMomentum** to open, or right-click the app → **Open**.
3. Complete onboarding. GitHub is optional.
4. For Keychain, notifications, and login-item behavior, prefer the **`.app` bundle**, not `swift run`.

### If you do not have a build yet

Use the [developer setup](#5-developer-setup) below to produce `build/DevMomentum.app`, then treat it like a received copy.

**Do not** commit personal tokens, OAuth client IDs from employer orgs, or your `DevMomentum.store` file into git.

---

## 5. Developer setup

### Prerequisites

1. Install **Xcode** or **Xcode Command Line Tools**:

   ```bash
   xcode-select --install
   ```

2. Confirm Swift:

   ```bash
   swift --version
   ```

   You should see Swift **6.0** or newer.

### Clone and build

```bash
git clone https://github.com/shekinahwebdev/devmomentum.git
cd devmomentum
```

### Run the test suite (recommended first step)

```bash
swift test
```

Tests use fixtures and stubs; they do **not** need the Keychain or a live GitHub token.

### Build and package the application

```bash
scripts/run.sh
```

| Command | Effect |
|---------|--------|
| `scripts/run.sh` | Release build, create `build/DevMomentum.app`, ad-hoc sign, **open** the app |
| `scripts/run.sh release --no-open` | Same build **without** launching |
| `scripts/run.sh debug` | Debug configuration binary inside the bundle |

The script also runs `scripts/prepare-branding.swift` and `scripts/prepare-sounds.swift` when outputs are missing or stale.

### Quick compile-only check (not for daily use)

```bash
swift build -c release --product DevMomentum
```

`swift run DevMomentum` can start the binary for a quick UI peek. **Keychain, notifications, and login items are unreliable** outside `build/DevMomentum.app` — use the bundle for real use.

### Generated artifacts (not in git)

- `.build/` — SwiftPM build tree  
- `build/DevMomentum.app` — packaged app  

### Optional smoke tests (against the bundle)

After `scripts/run.sh release --no-open`:

```bash
build/DevMomentum.app/Contents/MacOS/DevMomentum --keychain-smoke
build/DevMomentum.app/Contents/MacOS/DevMomentum --persistence-smoke
```

These exit after verifying Keychain round-trip and in-memory persistence.

---

## 6. GitHub authentication

DevMomentum uses **read-only** HTTPS calls to GitHub. It does **not** ship an OAuth **client secret**. You provide a **device-flow client ID** (or a **personal access token**).

### Recommended: OAuth device flow

1. On GitHub: **Settings → Developer settings → OAuth Apps → New OAuth App**.
2. **Homepage URL:** any URL you control.
3. **Authorization callback URL:** `https://github.com/login/device`.
4. Enable **Device flow**; copy the **Client ID** (no secret required in the app).
5. In DevMomentum **Settings → GitHub**, paste the client ID, start **Connect with GitHub**, approve the code on GitHub.

Default scope is **`read:user`** (profile and public contribution data). **Private repository access** is a separate, explicit choice because it may use the broader `repo` scope — DevMomentum still only sends **read** requests.

### Alternative: fine-grained personal access token

Use when you want **read-only** access to **specific** repositories (Contents, Issues, Pull requests as needed). Paste the token in Settings; the app validates it with `GET /user` before saving to the Keychain.

### Credential storage

- Service: `com.devmomentum.github-token`
- **Disconnect** removes the Keychain item.
- **Clear cache** removes stored contribution days and samples; the token remains until disconnect.
- **Export** writes local accountability data **without** the token.

Full sync behavior, rate limits, and failure modes: [docs/GITHUB_INTEGRATION.md](docs/GITHUB_INTEGRATION.md).

---

## 7. Directory structure and architecture

### Repository layout

```text
devmomentum/
├── README.md
├── CONTRIBUTING.md
├── CHANGELOG.md
├── LICENSE
├── SECURITY.md
├── .gitignore
├── Package.swift
├── scripts/
│   ├── run.sh
│   ├── prepare-branding.swift
│   └── prepare-sounds.swift
├── Sources/
│   ├── DevMomentumCore/
│   └── DevMomentum/
├── Tests/DevMomentumTests/
├── docs/
│   ├── ARCHITECTURE.md
│   ├── screenshots/
│   └── …
└── Resources/                 # Branding and sounds (bundled by scripts/run.sh)
```

### Architecture (runtime)

```text
SwiftUI views
    → AppModel (@MainActor)
        → GitHubClient (URLSession)
        → KeychainCredentialStore
        → LocalStore (SwiftData)
        → pure calculators (goals, streaks, reminders, learning math)
    → UserNotifications / SMAppService
```

- **`DevMomentumCore`** — types, GitHub parsing, policies, learning/project domain; testable without UI.
- **`DevMomentum`** — SwiftUI app shell and feature modules.

**Store file:** `~/Library/Application Support/DevMomentum/DevMomentum.store`  
Projects, learning tracks, goals, and challenges are JSON documents in an added table; legacy Phase 1 tables remain compatible.

Deeper design notes: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

### Technology stack

| Layer | Choice |
|-------|--------|
| Language | Swift 6, SwiftUI |
| Persistence | SwiftData |
| Charts | Swift Charts |
| GitHub | REST + GraphQL (`api.github.com`) |
| System | Keychain, UserNotifications, SMAppService |
| Tests | Swift Testing |
| Dependencies | **None** (no third-party packages) |

---

## 8. Running automated tests

From the repository root:

```bash
swift test
```

**Verified on this repository:** **70 tests** in **11 suites**, all passing (Swift Testing).

The suite covers GitHub parsing and client errors, streaks, goals, deadlines, reminders, challenges, learning rules, persistence migration, and related domain logic. It does **not** call live GitHub.

Details and coverage notes: [docs/TESTING.md](docs/TESTING.md).

**Packaged smoke (no GUI):** after `scripts/run.sh release --no-open`:

```bash
build/DevMomentum.app/Contents/MacOS/DevMomentum --persistence-smoke
```

**Isolated fresh data:** use a temporary `HOME` when opening the `.app`, or rely on the `freshStoreLoadsEmptyChallenges` automated test (temp SwiftData file; does not touch your production store).

**Contributor gate:** `swift test` must pass before you open a pull request.

---

## 9. Troubleshooting

### App won’t open (Gatekeeper)

The bundle is **ad-hoc signed**, not notarized. Use **Open** from the context menu once, or allow it under **Privacy & Security**.

### Keychain or GitHub “stuck” on Checking Keychain

Use the **`.app` bundle**, not `swift run`. If needed, disconnect in Settings and sign in again.

### Sync shows an error but old data remains

By design — failed syncs **do not** zero out cached days. Check token validity, rate limits, and network. Manual refresh respects GitHub’s reset window.

### Rate limited

DevMomentum backs off using `X-RateLimit-Reset` when present. Wait until the reset time; the menu bar may show rate-limited status.

### Notifications never fire

Notifications require **permission**, the app **running** (window may be closed; quit stops the loop), and the Mac **awake**. Check Settings for quiet hours and rest days.

### Login item does not stick

`SMAppService` can fail for ad-hoc bundles Launch Services does not treat as installed. Settings should surface the failure rather than silently failing.

### `swift test` fails to compile

The test target depends on both **DevMomentumCore** and **DevMomentum** — a SwiftUI or SwiftData compile error fails the whole command even if individual tests would pass.

### Branding or sounds missing in the bundle

Run `scripts/run.sh` from a clean state; it invokes prepare scripts when outputs are missing.

---

## 10. Contributing

Contributions are welcome. This project values **small, reviewable changes** and **tests for behavior**.

1. **Fork** the repository and create a branch (for example `feature/short-description`).
2. Make focused changes; match existing Swift style and module boundaries (domain logic in **DevMomentumCore**).
3. Run **`swift test`** and **`scripts/run.sh release --no-open`** if you touched UI or packaging.
4. Open a **pull request** with:
   - What problem you solve
   - How you tested it
   - Any migration or data implications
5. **Do not** commit tokens, `.store` files, or personal screenshots with private data.

See **[CONTRIBUTING.md](CONTRIBUTING.md)** for the full workflow, layout, and PR checklist.

**Code of conduct:** be respectful and constructive in issues and reviews.

**License:** [MIT](LICENSE).

---

## 11. Privacy, security, and local data

| Topic | Behavior |
|-------|----------|
| **GitHub token** | Keychain only (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`); not in the database or export |
| **Scopes** | Default read profile; private repo access is opt-in |
| **Network** | HTTPS to GitHub endpoints only for sync/sign-in |
| **Local Git** | Read-only metadata for a path you choose; no push/commit |
| **Analytics** | No third-party analytics SDK |
| **Sandbox** | Not sandboxed in current builds (see architecture doc) |
| **Logs** | Subsystem `com.devmomentum.DevMomentum`; no token or private repo names in logs |

Clear cache removes GitHub-synced rows from the store; disconnect removes the token.

Full write-up: [docs/SECURITY.md](docs/SECURITY.md). To **report a vulnerability**, see [SECURITY.md](SECURITY.md) at the repository root.

---

## 12. Limitations and roadmap

### Current limitations

- **v0.4.0 is in feature freeze** — new work should be bug fixes, security, performance, or validated user feedback (see [CHANGELOG.md](CHANGELOG.md)).
- **Manual accessibility and idle performance audits were not completed** for this release; automated tests and smoke scripts pass, but VoiceOver/contrast and Instruments measurements are still recommended before wide distribution.
- **No** Developer ID signing, **notarization**, or official public installer in this repo.
- Notifications only while the app process is allowed to run and OS policy permits delivery.
- Activity list is a **sample** from the latest successful sync, not full private history.
- GitHub does not expose a per-day public/private split; the UI explains restricted counts carefully.
- Private repos appear only when the current credential can read them.
- Baseline hours/topics are **self-reported**; they are not verified from GitHub.
- Learning and challenge stats may need a manual refresh after editing/deleting old sessions (ongoing hardening).

### Roadmap (from project docs)

- Developer ID signing and sandboxing suitable for distribution
- Richer repository / contribution analytics where the API allows
- Distribution beyond local ad-hoc builds

See [docs/DEVELOPMENT_PLAN.md](docs/DEVELOPMENT_PLAN.md) and [CHANGELOG.md](CHANGELOG.md).

---

## Documentation index

| Document | Purpose |
|----------|---------|
| [Contributing](CONTRIBUTING.md) | Branch workflow, tests, PR expectations |
| [Security policy](SECURITY.md) | Report vulnerabilities (root) |
| [Docs index](docs/README.md) | All technical guides |
| [Architecture](docs/ARCHITECTURE.md) | Design decisions and data flow |
| [GitHub integration](docs/GITHUB_INTEGRATION.md) | Sync queries, failures, caching |
| [Security](docs/SECURITY.md) | Threat model and credential handling |
| [Testing](docs/TESTING.md) | Coverage and smoke tests |
| [Development plan](docs/DEVELOPMENT_PLAN.md) | Phases and status |
| [Performance](docs/PERFORMANCE.md) | Performance notes |
| [Changelog](CHANGELOG.md) | Version history |

---

<p align="center">
  <strong>DevMomentum</strong> — personal engineering accountability on your Mac.
</p>