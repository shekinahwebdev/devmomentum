# Development plan

Version 0.3.0 is the build in this repository. Analytics, Activity History, and read-only local Git folders are implemented.

## Phase 1 — Functional foundation

Done in this build:

- Native SwiftUI app, design system, light and dark palettes
- Onboarding, including a path that continues without GitHub
- Keychain token, GraphQL contribution sync, REST profile check, optional commit-message reads
- Overview, contribution totals and charts, menu bar, study timer
- Local SwiftData cache and one inactivity notification
- Tests that do not need a token

## Phase 2 — Engineering accountability

Done in 0.2.0:

- Projects with milestones, several repositories, a logo, recorded activity, and deadline or inactivity reminders
- Learning tracks, templates, exercises, notes, milestones, and the existing study timer
- Goals with manual progress, a few automatic sources, and start dates in the future
- December 2026 challenge, including the calendar, checklist, reviews, and rest days, started only by approval
- 2027 targets, monthly checkpoints, and quarterly reviews, which cannot be activated before the year starts
- Commit, learning, project, deadline, goal, and challenge reminders

## Phase 3 — Advanced analytics

Done in 0.2.0 where the data is reliable:

- Annual heatmap, year selector, and previous-year cache
- Streaks that continue across 31 December when that day is cached
- 2027 pace, expected against actual

Still open:

- A public/private split of each calendar day. The API does not provide one, so the app shows a repository sample instead of a second heatmap
- Repository distribution that is more than the latest sync sample

## Phase 4 — Optimization and distribution

- Instruments passes against the targets in `PERFORMANCE.md`
- Accessibility pass beyond the labels already on the primary controls
- Sandbox and Developer ID signing
- Installation notes for a signed distribution build

## Decisions recorded with the implementation

- macOS 15 deployment target
- Swift package and `scripts/run.sh` instead of a generated Xcode project
- Swift Testing
- GitHub device flow, with a fine-grained personal access token as the narrower option
- No sandbox in the personal build
- Contribution totals are never the sum of the activity sample
- A restricted count of zero is not displayed as “no private work”
