# Contributing to Pare

This document describes how branches, commits, pull requests and versions are named in this repository.

## Branches

### Permanent branches

| Branch | Purpose | Who changes it |
|---|---|---|
| `main` | Stable code. Every commit on `main` is a version that has been tested on a device and is ready to install or release. | Only merges from `release/*` and `hotfix/*` branches. Never commit to it directly. |
| `develop` | Integration branch. Holds every finished feature that's waiting for the next release. | Merges from `feature/*`, `fix/*`, `chore/*` and `docs/*` branches. Never commit to it directly. |

### Working branches

Every change starts on its own short-lived branch, which is deleted after it's merged.

| Prefix | Use for | Branch from | Merge into |
|---|---|---|---|
| `feature/` | A new feature or a change in behavior | `develop` | `develop` |
| `fix/` | A bug fix in work that hasn't been released yet | `develop` | `develop` |
| `chore/` | Maintenance that users don't see: project settings, dependencies, cleanup, refactoring | `develop` | `develop` |
| `docs/` | Documentation only | `develop` | `develop` |
| `release/` | Preparing a version: final testing, version number, small fixes | `develop` | `main`, then back into `develop` |
| `hotfix/` | An urgent fix to a released version | `main` | `main`, then back into `develop` |

### Naming rules

Branch names take the form `prefix/short-description`.

- Use lowercase letters, numbers and hyphens only: no spaces, underscores or capital letters.
- Describe the change in 2 to 5 words.
- If there's a GitHub issue, put its number first: `feature/12-video-support`.
- Release and hotfix branches use the version number: `release/1.1.0`, `hotfix/1.0.1`.

| Good | Not good | Why |
|---|---|---|
| `feature/video-support` | `feature/Video_Support` | Capital letters and underscores |
| `fix/undo-after-delete` | `fix/bug` | Too vague to tell branches apart |
| `feature/12-album-search` | `caitlin-new-stuff` | No prefix, and doesn't say what changed |
| `chore/update-app-icon` | `feature/update-app-icon-and-fix-the-review-screen-crash` | Too long, and mixes two changes |

## Commit messages

Commit summaries follow [Conventional Commits](https://www.conventionalcommits.org), so the history shows at a glance what kind of change each commit is and how it affects the version.

### Summary format

```
type: description
```

| Part | Required | Rules |
|---|---|---|
| `type` | Yes | One of the types below, in lowercase. |
| `description` | Yes | What the commit does, written as an instruction ("add", "fix", "remove"; not "added" or "adds"). Lowercase first letter, no period at the end. |

Keep the whole summary to 50 characters or fewer, and 72 at most.

The repository's first commit is the one exception: its summary is just `Initial commit`, as in most repositories.

### Types

Each type matches a branch prefix and says how the change affects the next version number.

| Type | Use for | Branch prefix | Version change |
|---|---|---|---|
| `feat` | A new feature or a change in behavior | `feature/` | MINOR |
| `fix` | A bug fix | `fix/` or `hotfix/` | PATCH |
| `refactor` | Restructured code that behaves the same | `chore/` | None |
| `style` | Visual polish with no change in behavior: spacing, colors, copy | `feature/` or `chore/` | PATCH |
| `docs` | Documentation only | `docs/` | None |
| `chore` | Project settings, assets, cleanup | `chore/` | None |
| `release` | Setting the version number for a release | `release/` or `hotfix/` | Sets it |

A change that resets or loses users' saved data, or otherwise needs a MAJOR version, gets a `!` after the type, and a `BREAKING CHANGE:` line in the description saying what breaks: `feat!: store progress in iCloud`.

### Examples

| Good | Not good | Why |
|---|---|---|
| `feat: add swipe up to add photo to album` | `Added album feature` | No type, past tense |
| `fix: keep delete queue when deletion is cancelled` | `fix: bug fixes` | Doesn't say which bug |
| `style: use system blue for home page icons` | `feat: Change icon color.` | Wrong type, capital letter, period |
| `docs: add branch naming conventions` | `docs: updates` | Doesn't say what was documented |
| `release: v1.1.0` | `Version bump` | No type or version |

### Description

Optionally, leave a blank line after the summary and explain *why* the change was made; the code already shows *what* changed. Wrap lines at about 72 characters.

```
feat: add checkmark option for keep button

The heart read as "Favorite" to some testers. A checkmark is clearer
about what swiping right does.
```

In GitHub Desktop, the summary line goes in **Summary** and the rest goes in **Description**.

### One change per commit

Commit a bug fix and a new feature separately, so each can be reviewed or undone on its own, and each gets the right type.

## Pull requests

- Every merge into `develop` or `main` goes through a pull request on GitHub.
- **Title:** in the same format as a commit summary: `feat: add video support`.
- **Description:** what changed and how it was tested, for example "Tested on iPhone 15, light and dark mode".
- Merge only after the app builds and the change has been tried on a device or in the simulator.
- **Into `develop`:** use **Squash and merge**, keeping the pull request title as the commit summary. Each feature then appears in `develop` as one commit with a clear summary.
- **Into `main`:** use **Create a merge commit**, so the release keeps its full history.
- Delete the branch after merging. GitHub offers a button for this.

## Versions

Versions follow [semantic versioning](https://semver.org): `MAJOR.MINOR.PATCH`.

| Part | Increase when | Example |
|---|---|---|
| MAJOR | Something changes in a way that loses or resets user data, or the app is redesigned | `1.4.2` → `2.0.0` |
| MINOR | A feature is added | `1.4.2` → `1.5.0` |
| PATCH | Only bugs are fixed | `1.4.2` → `1.4.3` |

- **Working out the next version:** look at the commit types in `develop` since the last release. Any `!` means MAJOR. Otherwise, any `feat` means MINOR. Otherwise, any `fix` or `style` means PATCH.
- **Where to set it:** in Xcode, under the **Pare** target, **General → Identity → Version** (`MARKETING_VERSION`). Commit that change on the release branch as `release: v1.1.0`.
- **Tagging:** after a release is merged into `main`, tag that commit with the version, prefixed with `v`: `v1.1.0`. Tags are where the version lives in the history; feature commits don't include one, because their version isn't known until release.

## Workflow summary

### Building a feature

1. Switch to `develop` and pull the latest changes.
2. Create `feature/short-description` from `develop`.
3. Make your changes, committing as you go with summaries like `feat: add video support`.
4. Push the branch and open a pull request into `develop`, titled in the same format.
5. **Squash and merge** it, then delete the branch.

### Releasing a version

1. Work out the version from the commit types since the last release (see [Versions](#versions)).
2. Create `release/1.1.0` from `develop`.
3. Set the version in Xcode and commit it as `release: v1.1.0`. Test on a device, fixing only small issues here, each as its own `fix:` commit.
4. Open a pull request titled `release: v1.1.0` into `main`, and merge it with **Create a merge commit**.
5. Tag the merge commit on `main` as `v1.1.0`.
6. Merge `main` back into `develop` so it has the release changes.

### Fixing a released version urgently

1. Create `hotfix/1.0.1` from `main`.
2. Commit the fix as `fix: description`.
3. Set the version in Xcode and commit it as `release: v1.0.1`.
4. Merge into `main` and tag it `v1.0.1`.
5. Merge `main` back into `develop`.
