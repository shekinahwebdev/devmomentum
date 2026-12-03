# Public release 0.4.0 — verification record

**Version:** 0.4.0  
**Date:** 2026-12-03  
**License:** MIT (copyright unchanged, see [LICENSE](../LICENSE))

## Automated verification (this pass)

| Check | Result |
|-------|--------|
| `swift test` | **70 tests**, 11 suites, **0 failures** |
| Fresh store | `freshStoreLoadsEmptyChallenges` — empty challenges, tracks, projects |
| Challenge auto-seed | `AppModel` initializes `challenges = []`; `refreshChallengeStates()` only |
| Learning auto-seed | Templates via `addLearningTemplate` only (user action) |
| Privacy grep | No live tokens in source; December names only in legacy fixtures/tests/docs |
| `.gitignore` | `*.store`, backups, credentials patterns |

## Not verified in this pass (do not claim as passed)

- VoiceOver / keyboard navigation audit
- Idle CPU, memory, and GUI cold-start profiling (Instruments)
- Full packaged-app GUI walkthrough on an isolated `HOME`
- Notarized or Developer ID–signed distribution

## Build and package

```bash
git clone https://github.com/shekinahwebdev/devmomentum.git
cd devmomentum
swift test
scripts/run.sh release --no-open
open build/DevMomentum.app   # first launch may require Gatekeeper override
```

## Fresh install data

New installs use an empty SwiftData store until the user creates content. Personal December 2026 / 2027 challenges exist **only** as optional legacy fixtures in code for existing JSON round-trips — they are **not** inserted on launch.