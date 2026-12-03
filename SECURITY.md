# Security policy

## Supported versions

Security fixes target the **latest commit on `main`** and the current tagged release described in [CHANGELOG.md](CHANGELOG.md) (for example **0.3.0**).

Older local builds or forked branches are not supported unless maintainers explicitly say otherwise.

## Reporting a vulnerability

**Do not** open a public GitHub issue for security problems.

Please report vulnerabilities using **GitHub Private vulnerability reporting** (repository **Security** tab → **Report a vulnerability**), if enabled for the repository.

Include:

- A description of the issue and impact
- Steps to reproduce on a current `main` build
- Whether GitHub credentials or local data are involved

**Do not** paste OAuth client secrets, personal access tokens, Keychain exports, or full `DevMomentum.store` files into the report.

We aim to acknowledge reports within a reasonable timeframe. Critical issues (token leakage, unexpected network exfiltration) take priority.

## In-scope vs out-of-scope

| In scope | Out of scope |
|----------|----------------|
| Unexpected transmission of GitHub tokens or private repo data | Lost tokens on a machine you do not control |
| Logic that writes credentials into the SwiftData store or logs | Phishing or misuse of tokens you paste into other apps |
| Read-only Git commands escaping to writes | Employer/org GitHub policy blocking the app |
| Export including secrets when documented not to | Ad-hoc signing / Gatekeeper warnings on unsigned local builds |

## Product security model

DevMomentum stores the GitHub token in the **Keychain**, uses **HTTPS** to `api.github.com`, and does not include third-party analytics.

Full detail: [docs/SECURITY.md](docs/SECURITY.md).