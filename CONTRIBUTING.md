# Contributing to DevMomentum

Thank you for helping improve DevMomentum. This document describes how to propose changes, what we expect in a pull request, and how to stay aligned with the project’s architecture.

## Before you start

1. Read the [README](README.md) for motivation, requirements, and build steps.
2. Skim [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — domain logic belongs in **DevMomentumCore**; SwiftUI stays in **DevMomentum**.
3. For GitHub or credential behavior, see [docs/GITHUB_INTEGRATION.md](docs/GITHUB_INTEGRATION.md) and [docs/SECURITY.md](docs/SECURITY.md).

## Repository layout

```text
devmomentum/
├── README.md
├── CONTRIBUTING.md
├── CHANGELOG.md
├── LICENSE
├── SECURITY.md          # How to report vulnerabilities
├── Package.swift
├── Sources/
│   ├── DevMomentumCore/ # No SwiftUI — testable domain + GitHub client
│   └── DevMomentum/     # SwiftUI app
├── Tests/DevMomentumTests/
├── scripts/             # run.sh, prepare-branding, prepare-sounds
├── docs/                # Architecture, testing, integration guides
└── Resources/           # Branding and sounds (bundled by run.sh)
```

Generated paths (never commit):

- `.build/`
- `build/DevMomentum.app` (local package output)

## Development workflow

### 1. Fork and branch

```bash
git clone https://github.com/shekinahwebdev/devmomentum.git
cd devmomentum
git checkout -b your-handle/short-description
```

Use a clear branch name (`fix/sync-rate-limit`, `feature/learning-export`, etc.).

### 2. Build and test

```bash
swift test
scripts/run.sh release --no-open
```

- **`swift test`** must pass — this is the primary CI gate.
- Touching packaging or Keychain paths: run optional smoke tests:

  ```bash
  build/DevMomentum.app/Contents/MacOS/DevMomentum --keychain-smoke
  build/DevMomentum.app/Contents/MacOS/DevMomentum --persistence-smoke
  ```

### 3. Code guidelines

| Topic | Expectation |
|-------|----------------|
| **Scope** | One logical change per PR when possible |
| **Domain rules** | Add or extend types in `DevMomentumCore`; keep `AppModel` as orchestration |
| **UI** | Reuse `DesignSystem` components; match light/dark palettes |
| **Persistence** | Backward-compatible SwiftData migrations; never wipe user data silently |
| **GitHub** | Read-only API usage; no new outbound services or LLM APIs |
| **Secrets** | Never commit tokens, `.store` files, `.env`, or personal exports |
| **Tests** | Add Swift Testing coverage for non-trivial behavior in Core |
| **Docs** | Update `README.md`, `docs/`, or `CHANGELOG.md` when behavior changes |

### 4. Commit messages

Use clear, imperative subjects. Examples:

- `Fix rate-limit reset parsing when header is missing`
- `Add study-target steppers to learning track overview`
- `Document device-flow setup in README`

Group unrelated changes into separate commits or PRs.

### 5. Pull requests

Open a PR against `main` with:

- **Summary** — what problem this solves
- **Testing** — commands you ran (`swift test`, manual steps)
- **Data / migration** — any effect on `DevMomentum.store`
- **Screenshots** — for visible UI changes (no private account data)

Maintainers may ask you to split large PRs or add tests before merge.

## What we are not looking for (yet)

- Third-party package dependencies without discussion
- Features that require a backend or cloud account
- Changes that broadened GitHub scopes beyond read-only use
- Notarization / App Store signing infrastructure (tracked on the roadmap)

## License

By contributing, you agree that your contributions are licensed under the same terms as the project — see [LICENSE](LICENSE).

## Questions

Open a [GitHub issue](https://github.com/shekinahwebdev/devmomentum/issues) for bugs or design questions. For **security** issues, use [SECURITY.md](SECURITY.md), not a public issue.