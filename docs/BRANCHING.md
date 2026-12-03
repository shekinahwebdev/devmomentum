# Feature branch layout

The old `cursor/learning-workspace-redesign` branch was renamed and split into feature branches.

| Branch | Base | Contains |
|--------|------|----------|
| `main` | — | Released baseline (`f53c05f`) |
| `feature/learning-workspace-redesign` | `main` | **Committed** learning workspace redesign (`175d982`) |
| `feature/challenge-productization` | `feature/learning-workspace-redesign` | Focus Challenge phases 1–3 (uncommitted WIP on this branch) |
| `feature/open-source-docs` | `main` | CONTRIBUTING, LICENSE, docs/ renames, scripts, README (stash ready) |

## Suggested merge order

1. `feature/learning-workspace-redesign` → `main`
2. `feature/open-source-docs` → `main` (or parallel with learning)
3. `feature/challenge-productization` → `main` (after learning, or after merging learning into main)

## Restore open-source work

```bash
git checkout feature/open-source-docs
git stash list   # look for "feature/open-source-docs ready"
git stash pop stash@{n}
```

## Working tree

- Default checkout: `feature/challenge-productization` (challenge WIP).
- `feature/learning-workspace-redesign` is clean at `175d982` (no uncommitted files).

No commits were created during the split; commit on each branch when you are ready.