# Testing

Run `swift test` from the repository root. The suite does not read the Keychain and does not call GitHub. Responses come from JSON fixtures and a `URLProtocol` stub.

`swift test` builds the app as well as the library, so a SwiftData or SwiftUI compile error fails the command even though the tests themselves import only `DevMomentumCore`.

## What is covered

- GitHub snapshot parsing, including a calendar total that is not the sum of the category fields and not the sum of the activity sample
- 401 responses, including a body that contains a fake token and a repository name, which must not appear in the message the app would show
- REST 403 rate-limit headers and a GraphQL `RATE_LIMITED` payload
- Network failure mapped to a network error rather than an empty calendar
- Retry after HTTP 503, with the recorded delays and no extra attempt after success
- Streaks across rest days, an explicit zero, and a missing day that must not be invented as zero
- Goal progress when the target is zero and when the current value passes the target
- A deadline seven days out, due today, and overdue
- A cached “today” from yesterday, which stays unavailable
- Reminder eligibility: fresh zero, stale sync, duplicate send, contributions without commits, quiet hours, and a time before the reminder
- Sync backoff and rate-limit reset
- Legacy personal challenge fixtures (`LegacyChallengeFixtures`) for activation math and migration helpers
- `ChallengeProductTests`: template catalog, lifecycle grouping, no legacy names in public templates
- Study session elapsed time after a JSON round trip, which is the same data the app stores across a restart
- Menu bar text that uses an en dash when today’s count is not verified
- Date keys that do not move a GitHub day across a timezone, and an instant that does fall on different local days

## App checks that are not unit tests

These hit macOS and are run against `build/DevMomentum.app`:

- `--keychain-smoke` writes, reads, and deletes `devmomentum-test-token` in the test Keychain service
- `--persistence-smoke` saves and reloads preferences and a study session in an in-memory SwiftData store

## Latest run

30 November 2026, from this repository.

`swift test` reported 70 tests in 11 suites, all passed (Swift Testing). The XCTest runner printed “Executed 0 tests” because this target uses Swift Testing.

The 0.3.0 tests add device-code parsing, pending, slow-down, expiry, denial, and approval, the public-versus-private scope choice, separate 401, permission, and organization failures, the December suggestion migration, local git output, history filtering, and a learning topic saved before subtopics existed.

The new tests cover a streak that crosses 31 December, a cache merge that keeps a year the latest response did not include, a heatmap day that stays missing instead of zero, milestone progress, a commit that does not complete a learning track, a goal dated in the future, a commit reminder that still fires when other contributions exist, snooze and duplicate suppression, project inactivity from a recorded date while GitHub is unverified, December approval before the start date, and the refusal to activate 2027 early.

`PersistenceMigrationTests` opens a store created with the Phase 1 tables, reopens it with the document table added, and checks that the saved preference, study session, and a new project all come back.

The onboarding stepper warning from 0.1.0 is gone. The release build used for the measurements below completed without compiler warnings.

## Not covered

- A live GitHub token
- The notification permission prompt, which needs a person to approve it
- UI automation of onboarding
- Login-item registration on a Developer ID signed copy
