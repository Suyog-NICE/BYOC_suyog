# Phase 1: Remove stale integration tests

## Goal

Create a PR into the infra-ci repository that removes the old PHP version from the Jenkins job generation configuration, so that build and test jobs are no longer generated for the old version. Docker images are left untouched.

## Background: How infra-ci job generation works

Jobs are **not** defined as separate files per PHP version. Instead, `src/jobdsl/jobs/build/PlatformBackend.groovy` programmatically generates all jobs from list variables:

```groovy
final static List<String> phpVersions = ['8.2']
final static List<String> osFlavors = ['debian-bullseye', 'amazon']
final static List<String> ecValkeyClusters = ['7.1', '8.0']
```

The cartesian product of these lists (via `.combinations()`) is used to call `defineBuildJob()` and `defineTestJob()` for each combination. There are no separate files or config blocks per PHP version — it's all generated from a single loop.

After the PHP upgrade skill (Phase 5B), `phpVersions` will contain both the old and new versions (e.g., `['8.2', '8.4']`). The goal of this phase is to remove the old version entry.

**Important**: Removing a PHP version from `phpVersions` removes it from ALL generated job types (build, integration test, unit test). You cannot selectively remove only PR-triggered jobs — they all come from the same list. This is expected and correct for the unblock use case.

Deploy pipeline jobs are defined in separate files under `src/jobdsl/jobs/deploy/` per region and are **not** affected by this change.

## Step 1: Verify current state

```bash
cd repos/infra-ci
git fetch --all && git pull
```

Read `src/jobdsl/jobs/build/PlatformBackend.groovy` and confirm:
- The `phpVersions` list contains both old and new PHP versions (e.g., `['8.2', '8.4']`)
- The old version (below PHP_MIN) is present in the list

If `phpVersions` contains only the target version already, there is nothing to do — report this to the user and skip to Phase 2.

If `phpVersions` contains only the old version (the upgrade skill hasn't added the new one yet), stop and tell the user that Phase 5B of the upgrade skill needs to complete first.

## Step 2: Present change plan to the user

Show the user what will change:

| Current `phpVersions` | Proposed `phpVersions` | Effect |
|------------------------|------------------------|--------|
| e.g. `['8.2', '8.4']` | e.g. `['8.4']` | All build/test jobs for PHP 8.2 stop being generated |

**Present this table to the user** before making any changes. Only proceed after user confirms.

## Step 3: Create feature branch

```bash
git checkout -b JIRA_ID-php-PHP_MIN-remove-stale-integration-tests origin/master
```

Use the JIRA ID and PHP_MIN provided by the user. If either was not provided, ask for them.

## Step 4: Update the phpVersions list

Edit `src/jobdsl/jobs/build/PlatformBackend.groovy` to remove the old PHP version from the `phpVersions` list.

**Be surgical:**
- Only change the `phpVersions` list — remove the old version entry
- Do NOT modify any other lists, job definitions, or logic
- Do NOT touch Docker image definitions or references
- Do NOT touch any files under `src/jobdsl/jobs/deploy/`

Example change:
```groovy
// Before
final static List<String> phpVersions = ['8.2', '8.4']

// After
final static List<String> phpVersions = ['8.4']
```

## Step 5: Commit, push, and create PR

Commit with a message like:

```
chore: remove PHP 8.2 from Jenkins job generation

Old PHP version is no longer needed now that platform-backend
requires PHP >=PHP_MIN. This removes all generated build and test
jobs for the old version.
```

Push and create a PR following CLAUDE.md conventions.

## Step 6: Seed job re-run

After the PR is merged, the **Jenkins seed job must be re-run** for the removed jobs to actually disappear from Jenkins. Without re-running the seed job, the old jobs will remain visible (though they would no longer be triggered).

Notify the user that the seed job needs to be re-run and wait for confirmation that it has been done.

## Step 7: Verify and report

1. Verify the PR diff only removes the old PHP version from the `phpVersions` list
2. Report the PR URL to the user
3. **Wait for user to confirm the PR has been merged** before proceeding
4. After merge, remind user about the seed job re-run (Step 6)
5. Once merge + seed job re-run are confirmed, proceed to Phase 2
