# Architecture

DevMomentum is a native SwiftUI app. Phase 1 is a local-first dashboard with a small GitHub client. The domain rules live in `DevMomentumCore`, which has no SwiftUI dependency, so the tests can run without a window or a token.

## Why these choices

**macOS 15 minimum.** The installed SDK is macOS 26.5 and the Mac is on macOS 26.2. SwiftData, Charts, MenuBarExtra, and `SMAppService` exist on earlier systems, but SwiftData’s first release on macOS 14 had enough migration and context bugs that macOS 15 is the oldest version worth supporting for a daily driver. The project does not use macOS 26-only APIs, so a later public release is not locked to this OS.

**Swift package plus a signed app bundle.** XcodeGen is not installed. A hand-maintained Xcode project would be a second source of truth for every new file. `Package.swift` builds the library, the app, and the tests. `Scripts/run.sh` wraps the release binary in `DevMomentum.app`, writes the bundle identifier, and ad-hoc signs it. The bundle is what makes the Keychain, notifications, and login item addressable.

**Swift Testing.** The toolchain is Swift 6.3, which includes the Testing library. The checks are values in and values out, which fits `@Test` better than a UI test host. No test needs a GitHub token.

**Device flow, with a personal access token as the narrower option.** GitHub sign-in uses the device flow. The app sends the client ID the user enters and does not send a client secret. The resulting token is stored in the Keychain. A fine-grained personal access token remains available when read-only access to selected repositories is the better fit. The token is sent only as an `Authorization` header to `api.github.com`.

**Not sandboxed in Phase 1.** Ad-hoc signed sandboxed apps are unreliable, and Phase 3 needs read-only access to folders the user picks. The threat model for this version is a local app with no third-party SDK, HTTPS only, and the token in the Keychain. Sandboxing with a Developer ID signature belongs with distribution.

**SwiftData for the cache, pure functions for the rules.** Networking and policy return structs. The app maps those structs into SwiftData on the main actor. Sync is every 30 minutes by default, so a main-actor save is simpler than a second `ModelActor` and is not on the interaction path. The study timer’s restart behavior is a value (`accumulated` plus `runningSince`), which is what gets stored.

The store file is `~/Library/Application Support/DevMomentum/DevMomentum.store`. SwiftData’s default, when no URL is passed, is `~/Library/Application Support/default.store`. That name is shared by any other local app that also omits a URL, so the configuration passes an explicit URL. If that file does not exist yet and the legacy `default.store` contains this app’s `ZPREFERENCERECORD` table, the first launch copies it and then leaves the old file alone.

Projects, learning tracks, goals, challenges, and notification receipts are JSON documents in one added table. The Phase 1 tables are unchanged. Opening a store that predates that table keeps the preferences and study sessions. The model loads that store before the first frame so a default preference value cannot overwrite a saved one.

**One GraphQL request for the year and for today.** GitHub’s `contributionsCollection` can be aliased twice in one query. A failed detail query falls back to a calendar-only query so a problem reading one repository does not wipe the totals. Commit messages are a separate, best-effort REST read of at most four repositories, and they are never added into the totals.

## How the pieces talk

```text
SwiftUI views
    → AppModel (MainActor)
        → GitHubClient (URLSession, off the main actor while waiting)
        → KeychainCredentialStore
        → LocalStore (SwiftData)
        → NotificationPolicy, StreakCalculator, GoalMath (pure)
    → UserNotifications / SMAppService
```

`AppModel` owns one sleep loop. When it wakes, it syncs only if the schedule says a sync is due, then evaluates the reminder. Manual refresh cancels the previous sync generation so a late response cannot overwrite a newer one. A failed sync updates the error and the retry time. It does not replace the cached days with zeros.

## Swift and system concepts

- **Value types** carry GitHub snapshots, preferences, and study sessions. Copying them is the state change. The UI observes the class `AppModel`, which replaces those values after a sync.
- **MainActor** keeps SwiftData and SwiftUI on the main actor. `GitHubClient` is `Sendable` and does the waiting in `URLSession`.
- **Structured concurrency** is the sync task and the single schedule loop. There is no timer while the app is idle and no study session is running. The one-second study clock exists only in the view that is showing a running session.
- **Keychain** uses `SecItem` with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, so the item is not marked for iCloud Keychain sync.
- **Date keys** stay as `yyyy-MM-dd` strings. Turning a GitHub day into a `Date` and back through a local timezone can move the day backward. “Today” is computed with the Mac’s calendar, and GitHub day strings are compared as strings.

## Tradeoffs

- The recent activity list is a sample, capped and replaced on each successful sync. It is not a history. Phase 3 can append a real log without changing the total-counting rule.
- Streaks use the current calendar year returned by GitHub. A streak that began last year is incomplete until an earlier range is fetched. In December 2026 the current year already includes November.
- Commit messages come from the default branch and are labeled that way. They are not assumed to be the contribution event they sit next to.
- Closing the window leaves the app running so the menu bar and the reminder loop remain. Quitting stops both. Reminders cannot fire while the process is gone.
