## Phase 8: Platform Backend Dependency Update

> Regenerate platform-backend's `composer.lock` to pull in the Phase 7 tags.

**Execution**: Run this phase in **1 subagent**. It creates a feature branch, triggers the composer update workflow, and creates a lock-file-only PR. The orchestrator waits for user confirmation before proceeding.

Phase 7 widened and tagged all first-party dependencies, but platform-backend's `composer.lock` still pins the old versions. This phase regenerates the lock file so platform-backend resolves the newly tagged packages.

### Step 1 — Create a feature branch

```bash
gh api repos/BrandEmbassy/platform-backend/git/refs \
  -f ref="refs/heads/JIRA_TICKET_ID-update-first-party-deps" \
  -f sha="$(gh api repos/BrandEmbassy/platform-backend/git/ref/heads/master --jq '.object.sha')"
```

### Step 2 — Trigger the Composer Update workflow

```bash
gh workflow run "PHP Composer Update First-Party Dependencies" \
  --repo BrandEmbassy/platform-backend \
  --ref JIRA_TICKET_ID-update-first-party-deps
```

Wait for the workflow to complete:

```bash
# Find the run
gh run list --repo BrandEmbassy/platform-backend \
  --workflow="PHP Composer Update First-Party Dependencies" --limit 1

# Watch until completion
gh run watch <run-id> --repo BrandEmbassy/platform-backend
```

The workflow will run `composer update brandembassy/* --with-all-dependencies` and commit the updated `composer.lock` directly to the branch.

### Step 3 — Create the PR

Create a PR from `JIRA_TICKET_ID-update-first-party-deps` targeting `master`:

Title format: `JIRA_TICKET_ID chore: update first-party dependency versions for PHP PHP_TARGET`

Present the PR to the user. This is a lock-file-only change — all existing CI jobs must pass on PHP_SOURCE.

**Completion:** The user confirms the PR has been merged.
