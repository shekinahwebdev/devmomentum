# Challenge goal scoring reference

This document describes how DevMomentum calculates challenge goal progress. Legacy personal challenges (December 2026, 2027) keep **id-based** rules unchanged.

## Automatic vs manual

- **Automatic** goals are derived from GitHub verification, completed study sessions, project milestones, checklists, or reviews.
- **Manual** goals use the progress stepper on the challenge detail page only.
- **GitHub commits** are excluded from overall percent when verification is missing (not treated as zero).

## Goal kinds (new challenges)

| Kind | Source | Notes |
|------|--------|-------|
| `commits` | `ChallengeCommitWindow` for challenge dates | Requires successful GitHub window sync |
| `activeCodingDays` | Checklist engineering days or annual engineering-day set | Annual policy uses contributions + sessions + project work |
| `codingHours` | Completed session hours in window | Legacy id excludes Machine Learning track names |
| `focusHours` | Completed sessions with `plannedDuration > 0` | Does **not** include undirected study time |
| `learningHours` | Session hours (optional track filter) | All completed sessions in window |
| `learningSessions` | Session count (optional track filter) | One per completed session |
| `milestones` | Project milestones with `completedOn` in window | Baseline milestones ignored |
| `restDays` | Checklist `isRest` marks | |
| `weeklyReviews` | Weekly review toggles | |
| `completedProjects` | Projects with status `.completed` and in-window activity or deadline | |
| `completedTopics` | Topics with standing `.completed` and exercise completion dates in window | Requires completion dates on exercises |
| `completedModules` | Modules where all topics completed; latest exercise completion in window | |
| `customChecklistCompletions` | Sum of `itemCompletions` for checklist item ids | Includes archived item ids for history |

## Legacy id goals (existing data)

| Id | Behavior |
|----|----------|
| `python-sessions`, `python` | Tracks whose name contains “Python” |
| `ml-hours` | Tracks whose name contains “Machine Learning”; hours not added to `coding-hours` |
| `oss`, `articles`, `products`, `ml-projects` | Manual recording only |

## Known limitations

1. **Focus hours** — Only sessions started with a **planned focus duration** count. Open-ended study timers without `plannedDuration` do not contribute.
2. **Focus vs learning** — The same timed session can contribute to both `focusHours` and `learningHours` if both goals exist; use distinct goals intentionally.
3. **Completed topics/modules** — Depend on exercise `completedOn` and topic standing; sessions alone do not complete topics.
4. **Completed projects** — Uses status `.completed` plus in-window activity or deadline; no separate “completed on” field at project level.
5. **Weekly checklist items** — Labeled weekly; completion is still recorded per day (no automatic once-per-week cap).
6. **Overlapping challenges** — The same GitHub window or session can count toward multiple challenges that share dates.