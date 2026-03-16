# Phase 6: Update platform-backend dependencies

## Goal

After Phases 4 and 5, libraries have been bumped and tagged but platform-backend still pins old versions. This phase updates platform-backend's `composer.json` to require the new major versions. The lock file regeneration is left to the user.

## Step 1: Check if this phase is needed

Review the results from Phase 5. If no packages were tagged with a new major version (i.e. all packages were either bumped with minor/patch tags or skipped), this phase can be skipped — the user only needs to run `composer update` in platform-backend to pull the new minor/patch tags. Notify the user and finalize the skill.

## Step 2: Create feature branch

```bash
cd repos/platform-backend
git fetch --all && git pull
git checkout -b JIRA_ID-php-PHP_MIN-update-major-deps origin/master
```

Use the same JIRA ID from Phase 1.

## Step 3: Update composer.json

For each library that was tagged with a new major version in Phase 5, update its version constraint in `composer.json` (`require` or `require-dev`) to allow the new major version.

Do **not** attempt to regenerate the lock file.

## Step 4: Commit, push, and create PR

Commit with a message like:

```
chore: update to new major versions of PHP PHP_MIN libraries

Updated composer constraints for libraries that received a major
version bump as part of the PHP PHP_MIN unblock process.
```

Push and create a PR following CLAUDE.md conventions.

**Warn the user clearly:**

> CI will fail because `composer.lock` is out of sync with `composer.json`.
> You need to run `composer update --ignore-platform-reqs` to regenerate the lock file and push the updated `composer.lock`.
>
> Note: this manual step is a known limitation — automating lock file regeneration in a CI-first workflow is a WIP and may be improved in the future.

## Step 5: Wait for CI

After the user has pushed the regenerated lock file, watch CI. All jobs should pass. If anything fails, investigate and fix.

## Step 6: Finalize

1. Report the PR URL to the user
2. **Wait for user to confirm the PR has been merged**
3. The skill run is now complete
