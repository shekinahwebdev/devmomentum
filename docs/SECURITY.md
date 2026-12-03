# Security

DevMomentum is a personal local app. It does not embed a token, send repository contents anywhere except GitHub’s own API, or include an analytics SDK.

## Credentials

- The GitHub token is stored with `SecItem` under the service `com.devmomentum.github-token` and the account `github`.
- Accessibility is `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
- The Keychain label is “DevMomentum GitHub token”. The token is not copied into the label, the database, logs, or crash text that this app writes.
- Error text shown in the interface is written by the app. Raw GitHub bodies are not stored, because those bodies can name a private repository or echo part of a request.
- Disconnect deletes the Keychain item. The smoke test uses a different service, `com.devmomentum.tests`, and deletes its dummy value before it exits.

## Network

- GitHub API calls use `https://api.github.com`.
- Device sign-in uses `https://github.com/login/device/code` and `https://github.com/login/oauth/access_token`. Those requests send the client ID and, while waiting, the device code. They do not send a client secret.
- Read requests after sign-in: `GET /user`, `POST /graphql` with a query, and at most four `GET /repos/{owner}/{repo}/commits` calls.
- The token travels in the `Authorization` header and is not put in a URL.

## Private repositories

The token should be created with access only to repositories the user is willing to read on this Mac. DevMomentum cannot grant itself access to an employer repository the token cannot see. Hiding private names is on by default. Clearing the cache deletes the stored names.

## Local database

Contribution days, activity samples, preferences, and study sessions live in `~/Library/Application Support/DevMomentum/DevMomentum.store`. That file is not the Keychain. It can contain a GitHub login, an avatar URL, repository names, and commit messages from a successful sync. Clearing the cache deletes the GitHub rows. Disconnecting deletes the token and does not by itself delete that file.

## OAuth and personal access tokens

Device flow is the recommended sign-in. The default scope is `read:user`, which covers the profile and public contribution data. Private repository access requires GitHub’s `repo` scope. That scope can also change repositories. DevMomentum asks before requesting it and still sends only read requests. A fine-grained personal access token remains available when read-only access to specific repositories is the better fit.

A rejected credential, a permission failure, an organization policy, a rate limit, and a GraphQL failure are separate messages. Those messages do not include the response body.

## Local Git

Settings can read `git` metadata for a folder you select: branch, last commit, and unpushed count when an upstream exists. The commands are read-only. A missing upstream is reported as unknown, not zero. The app does not search the disk for repositories.

## What this version does not do

- It does not sandbox the process. See `ARCHITECTURE.md` for why.
- It does not write to GitHub or to local repositories.
- Login-at-login uses `SMAppService.mainApp` and can fail for an ad-hoc signed bundle that Launch Services does not consider installed. The Settings screen shows that failure instead of pretending the switch worked.

## Logs

The logger subsystem is `com.devmomentum.DevMomentum`. Sync logs say that a sync succeeded or failed. They do not include the token, commit messages, or repository names.
