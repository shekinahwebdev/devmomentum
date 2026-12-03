# Changelog

## Unreleased

_Feature freeze: accept bug fixes, security, performance, and measured user feedback only._

## 0.4.0 — 2026-12-03 — Productization release

### Checklist management and scoring (pre-freeze)

- Challenge create/edit sheets include checklist editor: add, rename, reorder, daily/weekly cadence, archive/restore.
- Focus challenge hours count only sessions started with a planned focus duration.
- [docs/CHALLENGE_SCORING.md](docs/CHALLENGE_SCORING.md) documents metrics and limitations.

### Focus Challenge — Phase 2 (productization)
- Full challenge record statuses: draft, upcoming, active, completed, ended, and archived.
- Archive, restore, duplicate, mark completed, and permanent delete (challenge-only) actions.
- Generalized goal kinds with stable identifiers, track filters, and legacy December/2027 scoring preserved.
- Configurable daily checklist items with historical `itemCompletions` keys.
- Challenge analytics summary on the detail view; expanded public template library.
- Motivation, success criteria, and validation on create/edit sheets.

### Focus Challenge — Phase 3 (audit notes)
- Confirmed learning templates and challenge templates remain opt-in (no auto-seed on launch).
- Privacy scan found no embedded live tokens; legacy fixture names remain test-only.

### Focus Challenge (public-ready)

- Removed automatic seeding of personal December 2026 and 2027 challenges on first launch.
- Added optional challenge templates (30-day, 100 days, monthly, open source, deep work, annual, custom) that never auto-create plans.
- Rebuilt Focus Challenge UI: empty state, create flow, template browser, and dynamic active/upcoming/ended lists.
- Overview and reminders use generic challenge names; existing stored challenges and progress are preserved.

### Visual redesign

- Overview, Contributions, Projects, Learning, Goals, Focus Challenge, Analytics, Activity History, Settings, onboarding, and the menu bar use the same dark-first visual system, with a light appearance.
- Project and learning tracks open into their own workspaces. The study timer opens in a focus sheet and still uses the existing session record.
- The Keychain read stays off the first frame. Until it finishes, the sidebar says “Checking Keychain” instead of treating the account as disconnected.
- No stored goals, projects, sessions, challenges, or GitHub cache are rewritten by the redesign.
- The Dock, Finder, and in-app symbol use the supplied DevMomentum icon. The menu bar uses a monochrome ascending-block mark.
- The release bundle includes the official application icon and a template menu-bar symbol. The sidebar, onboarding, and About section use that identity.
- Onboarding is a five-step introduction. Preview numbers are illustrative. Existing targets change only after confirmation, and replaying it keeps the GitHub credential.
- Projects can be created, imported from repositories the current GitHub credential can already read, or registered with existing progress. Learning tracks can start from a curriculum, a template, or topics already completed. Baseline progress is stored separately from sessions and challenge counts.

## 0.3.0 — Device sign-in and the remaining accountability screens

- GitHub device flow is the recommended sign-in. A personal access token remains available, and GitHub can still be skipped.
- Private repository OAuth access is off until you opt in, because that scope can also write.
- Credential failures are split into an invalid credential, missing permission, an organization policy, rate limit, and a GraphQL failure.
- Analytics, activity history, local read-only Git folders, data export, and appearance settings are available.
- The December suggestion now includes 50 counted commits, 25 coding hours, and 5 hours of machine learning exploration. An unstarted copy of the old suggestion is updated. An approved challenge is not.

## 0.2.0 — December challenge, projects, learning, and goals

- Projects, learning tracks, goals, and the December challenge are usable. Analytics and Activity History remain marked Later.
- The December challenge starts only after approval. The 2027 challenge can be edited now and cannot be activated before 1 January 2027.
- The contribution heatmap reads cached calendar days, including the previous year when a sync returns it. Missing days stay blank.
- The daily reminder follows the commit target. Other contribution types do not close it. Project, learning, deadline, goal, and challenge reminders use the same quiet hours, rest days, and snooze.
- The local database keeps its existing tables. New records live in an added document table.

## 0.1.0 — Phase 1 foundation

- Native macOS app with onboarding, overview, contribution charts, settings, and a menu bar.
- GitHub read sync with Keychain storage, rate-limit handling, and a cache that survives a failed refresh.
- Daily inactivity reminder that requires a recent successful sync.
- Study timer persisted across relaunch.
- December 2026 and 2027 challenge templates are present as data and are not activated.
- The SwiftData file is `~/Library/Application Support/DevMomentum/DevMomentum.store`, not the shared `default.store`.
