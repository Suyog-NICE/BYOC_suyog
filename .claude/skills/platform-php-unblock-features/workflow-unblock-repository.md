# Shared Workflow: Unblock a repository

This is a reusable workflow for tightening the PHP constraint, updating Rector, cleaning up CI matrices, and iteratively fixing CI in a single repository. It is referenced by multiple phases.

## Inputs

- **REPO_PATH**: path to the repository or monorepo subpath (e.g. `repos/platform-backend` or `repos/services-monorepo/libraries/<name>`)
- **REPO_NAME**: human-readable name (e.g. `platform-backend` or `services-monorepo`)
- **JIRA_TICKET_ID**: the JIRA ticket ID for the branch name
- **PHP_MIN**: the new minimum PHP version

**Monorepo note**: When REPO_PATH points to a subpath within `services-monorepo` (e.g. `repos/services-monorepo/libraries/foo`), the git operations (branch, commit, push, PR) target the monorepo root (`repos/services-monorepo`), while file modifications (composer.json, rector.php, CI workflows) target the subpath. Multiple monorepo-split packages from the same tier should share a single branch and PR.

## Step 1: Create feature branch

```bash
cd REPO_PATH
git fetch --all && git pull
git checkout -b JIRA_TICKET_ID-php-PHP_MIN-unblock-features origin/master
```

## Step 2: Tighten composer.json constraint

Update the `php` constraint in `require` to `>=PHP_MIN`. For example, if PHP_MIN is `8.4`:

```json
"require": {
    "php": ">=8.4",
    ...
}
```

If the constraint already matches or exceeds PHP_MIN, skip this step and note it.

## Step 3: Update rector.php

Read the current `rector.php` configuration. Identify which set entries are configured and **which naming pattern is in use**:

- **Individual sets** (`SetList::PHP_80`, `SetList::PHP_81`, ...): Each entry covers one PHP version. This is the pattern used when the repository adds version-specific sets on top of a shared base (e.g. `brandembassy/coding-standard`'s `default-rector.php` which provides `LevelSetList::UP_TO_PHP_74`).
- **Cumulative sets** (`LevelSetList::UP_TO_PHP_82`): A single entry that includes all rules from PHP 5.3 up to the specified version.

**Match the existing pattern when adding new sets:**

- If the repo uses **individual sets**: Add each missing version up to PHP_MIN. For example, if PHP_80 and PHP_81 exist and PHP_MIN is `8.4`, add `SetList::PHP_82`, `SetList::PHP_83`, `SetList::PHP_84`.
- If the repo uses a **cumulative set**: Replace it with the cumulative set for PHP_MIN. For example, replace `LevelSetList::UP_TO_PHP_82` with `LevelSetList::UP_TO_PHP_84`.
- **Do NOT mix patterns** — never add a cumulative `LevelSetList::UP_TO_PHP_84` alongside individual `SetList::PHP_80` entries, as this creates duplicate/conflicting rules.
- **Do NOT touch sets from shared libraries** (e.g. `LevelSetList::UP_TO_PHP_74` loaded via `brandembassy/coding-standard`'s `default-rector.php`) — only modify sets defined in the repository's own `rector.php`.

**Update `withPhpVersion()` to match PHP_MIN.** For example, if PHP_MIN is `8.4`, set `withPhpVersion(PhpVersion::PHP_84)`. This is critical — without it, Rector's type inference and rule applicability still target the old version, causing some rules from the new set lists to silently skip.

Analyze the current skip list in rector.php:
- Present to the user any skip entries that might no longer be necessary given the new minimum version
- **Do NOT remove any skip entries yourself** — only suggest removals and let the user decide

**If the repository has no `rector.php`**: Warn the user that Rector is not configured in this repository and needs to be set up before proceeding. Wait for user to confirm that Rector has been added and merged before continuing.

## Step 4: Clean up CI matrices

Find all GitHub Actions workflow files (`.github/workflows/*.yml`).

For each workflow that has a PHP version matrix:
- Remove all PHP versions below PHP_MIN from the matrix
- If only PHP_MIN remains, simplify the matrix if appropriate (but keep it as a matrix for future extensibility)

For each workflow that has a hardcoded PHP version (e.g. `php-version: '8.2'` without a matrix):
- Update the hardcoded version to PHP_MIN

Verify that no workflow references old PHP versions in any other form (e.g. container images, setup scripts).

## Step 5: Verify CI job coverage

Before committing, verify that the repository's GitHub Actions workflows include the following jobs. These are essential for the iterative CI fix loop in subsequent steps.

**Required (halt if missing):**
- **Rector dry-run job**: Must exist. If not, notify the user that a Rector dry-run CI job needs to be added. Wait for user to confirm it has been merged before continuing.
- **ECS dry-run job**: Must exist. If not, notify the user that an ECS dry-run CI job needs to be added. Wait for user to confirm it has been merged before continuing.
- **PHPStan job**: Must exist. If not, notify the user that a PHPStan CI job needs to be added. Wait for user to confirm it has been merged before continuing.

**Recommended (warn if missing):**
- **PHPUnit job**: Should exist. If not, warn the user that the repository has no unit test CI job and the codebase is effectively untested. This is not a hard blocker — proceed after warning.

## Step 6: Commit and push

If no changes were made (everything already up to date), skip to finalize and report that no PR was needed.

Otherwise, create a single commit:

Push and create a PR.

Title format: `JIRA_TICKET_ID feat: tighten PHP constraint to >=PHP_MIN and update rector sets`

## Step 7: Wait for CI — Rector dry-run

Watch the GitHub Actions checks. The **rector dry-run job is expected to fail** — rector will now suggest additional refactorings enabled by the new PHP version sets.

When it fails:
1. Read the rector dry-run output carefully
2. Apply all suggested changes to the source code
3. Commit and push

If the job passes, move on.

## Step 8: Wait for CI — Coding standards (ECS)

After the rector fixes, the **coding standards job will likely fail** — rector's output often doesn't conform to project coding standards.

When it fails:
1. Read the ECS dry-run output
2. Apply all formatting fixes to the source code
3. Commit and push

If the job passes, move on.

## Step 9: Wait for CI — Static analysis and unit tests

After ECS fixes, verify the remaining CI jobs:

- **PHPStan (static analysis)**: Should pass. If not, fix type errors introduced by rector changes.
- **Unit tests**: Should pass. If not, fix test failures caused by the refactoring.

**Safety valve**: If CI has an unexpectedly large number of errors at this stage, do NOT attempt to fix them all. Instead:
1. Summarize the error landscape (categories, counts, patterns)
2. Present the summary to the user
3. Halt and wait for user guidance — they may point you in the right direction

## Step 10: Finalize

Once all CI jobs are green:
1. Verify old PHP version jobs are no longer running in the workflow
2. Report the PR URL to the user
