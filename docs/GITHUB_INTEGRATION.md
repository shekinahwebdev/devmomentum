# GitHub integration

DevMomentum reads `https://api.github.com` over HTTPS. Sign-in can also call `https://github.com/login/device/code` and `https://github.com/login/oauth/access_token`. It does not send mutations and does not send a client secret. The query strings are checked in tests for the absence of `mutation`.

Device flow polls only during an authorization you started, at the interval GitHub returns, and adds five seconds after `slow_down`. `authorization_pending` keeps waiting. Expiry, denial, a disabled device flow, and a rejected client ID stop the poll. The access token is stored in the Keychain and then checked with `GET /user`.

The schema notes below were checked against GitHub’s public GraphQL schema (`schema.docs.graphql`) while this phase was written.

## What a sync requests

One GraphQL query aliases three `contributionsCollection` fields:

- `year`: 1 January of the local calendar year through the end of today. `to` is inclusive in GitHub’s schema (“before and up to (including) this time”).
- `previousYear`: the whole previous calendar year, calendar fields only. It exists so a streak can cross 31 December without inventing the missing days.
- `today`: the start of the local day through the last second of that day.

A year older than that is loaded only when you choose it. That is one request, not a poll. Days for a year that was not returned stay in the cache. A failed sync does not delete them.

Each collection asks for the calendar, `totalCommitContributions`, issue, pull request, review, and repository-creation counts, `restrictedContributionsCount`, and `hasAnyRestrictedContributions`. The year collection also asks for a short sample of recent commit, issue, pull request, and review contributions.

If that query returns a GraphQL error without data, the client retries a calendar-only query. Authorization failures and rate limits are not retried as a smaller query.

After a successful detailed query, the client may call the REST commits endpoint for at most four repositories, filtered with `author=<login>` and `per_page=1`. A 403 or 404 leaves the message as unavailable. Those commits are labeled “latest default-branch commit” and are not added to any total.

`GET /user` is used only to validate a token before it is saved.

## Contributions are not commits

| Shown in the app | GitHub source | What it is not |
| --- | --- | --- |
| Total contributions | `contributionCalendar.totalContributions` | The sum of the category fields |
| GitHub-counted commits | `totalCommitContributions` | `git rev-list`, unpushed commits, or commits only on a feature branch |
| Today’s commits | The today collection’s `totalCommitContributions` | A zero left over from yesterday’s cache |
| Recent activity | A capped sample | A complete history, and not an input to the totals |

GitHub generally counts a commit toward the profile graph when it is on the default branch or `gh-pages`, the author email is attached to the account, and the repository is eligible. Commits that exist only on this Mac do not appear. DevMomentum says that on the today card. Local repository scanning is a later phase and will be labeled separately.

The category fields can add up to a different number than the calendar total. The tests use a fixture where those numbers differ, and the app displays the calendar total as the total.

## Private activity

`restrictedContributionsCount` is “a count of contributions made by the user that the viewer cannot access.” GitHub’s schema says it is only non-zero when the user has chosen to share private contribution counts.

A zero therefore does not mean “no private work.” It can mean the profile setting is off, or that this token can already see the private repositories so those contributions are inside the combined totals instead of in the restricted count. The app explains that. It does not print a private total of zero.

Private repository names stay in the local database so the mask can be turned off without another download. The display hides them by default. Restricted records do not keep the repository name at all.

## Failure behavior

- 401: the token is rejected. Cached days stay. The user can disconnect or replace the token.
- Rate limit: the client reads `X-RateLimit-Reset` when GitHub sends it, and the scheduler will not call again until that time. A manual refresh during the window explains the wait instead of sending another request.
- Network and 5xx: up to three attempts, waiting 1s, 2s, then 4s. Then the error is stored and the cache remains.
- A sync that never succeeded does not display today’s count as zero.
- A successful sync whose stored day is not the Mac’s current day is not displayed as zero either.

The default interval is 30 minutes. The loop sleeps until the next sync or the reminder, whichever is sooner, and at most six hours, so a changed clock is noticed. There is no continuous poll.

## URL cache

The session is ephemeral, with `urlCache = nil` and `reloadIgnoringLocalCacheData`, so private repository names from a response are not written to the system URL cache. The local database is the cache the user can clear.
