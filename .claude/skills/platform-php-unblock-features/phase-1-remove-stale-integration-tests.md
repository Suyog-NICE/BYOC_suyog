# Phase 1: Remove stale integration tests

## Goal

Create a PR into the infra-ci repository that removes Jenkins job configurations for old PHP versions that are no longer needed. **Only target PR-triggered (pull request) integration test jobs.** Leave production deploy, QA, and all other job types untouched. Docker images are also left untouched.

## Step 1: Analyze infra-ci structure

```bash
cd repos/infra-ci
git fetch --all && git pull
```

Identify how platform-backend Jenkins jobs are configured. Look for:
- Job definition files / DSL scripts that reference platform-backend
- PHP version matrices or version-specific job definitions
- Trigger configurations — distinguish between PR-triggered jobs and other triggers (deploy, QA, scheduled, etc.)

## Step 2: Identify removal targets

For each job configuration found, classify it:

| Job | Trigger | PHP Version | Action |
|-----|---------|-------------|--------|
| ... | PR | < PHP_MIN | **REMOVE** |
| ... | PR | >= PHP_MIN | Keep |
| ... | Deploy/QA/other | any | **Keep (do NOT touch)** |

**Present this table to the user** before making any changes. Only proceed after user confirms the removal targets are correct.

## Step 3: Create feature branch

```bash
git checkout -b JIRA_ID-php-PHP_MIN-remove-stale-integration-tests origin/master
```

Use the JIRA ID and PHP_MIN provided by the user. If either was not provided, ask for them.

## Step 4: Remove targeted job configurations

Remove only the PR-triggered job configurations for PHP versions below PHP_MIN.

**Be surgical:**
- If jobs are defined as separate files per PHP version, delete only the old version files
- If jobs are defined in a matrix/loop, remove the old version entries from the matrix
- If a job references a specific PHP version in its name/config, remove only that job

**Do NOT touch:**
- Any deploy pipeline jobs
- Any QA jobs
- Any Docker image definitions or references
- Any jobs triggered by anything other than pull requests
- Any jobs for PHP versions >= PHP_MIN

## Step 5: Commit, push, and create PR

Commit with a message like:

```
chore: remove PR-triggered Jenkins jobs for PHP versions below PHP_MIN

Old integration test jobs are no longer needed now that platform-backend
requires PHP >=PHP_MIN.
```

Push and create a PR following CLAUDE.md conventions.

## Step 6: Seed job re-run

After the PR is merged, the **Jenkins seed job must be re-run** for the removed jobs to actually disappear from Jenkins. Without re-running the seed job, the old jobs will remain visible (though they would no longer be triggered).

Notify the user that the seed job needs to be re-run and wait for confirmation that it has been done.

## Step 7: Verify and report

1. Verify the PR diff only removes PR-triggered jobs for old PHP versions
2. Report the PR URL to the user
3. **Wait for user to confirm the PR has been merged** before proceeding
4. After merge, remind user about the seed job re-run (Step 6)
5. Once merge + seed job re-run are confirmed, proceed to Phase 2
