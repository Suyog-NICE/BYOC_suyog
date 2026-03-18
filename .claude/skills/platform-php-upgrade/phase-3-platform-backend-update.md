### Phase 3: Platform Backend Update

> Prepare platform-backend for PHP_TARGET compatibility without actually switching to the target version yet.

This phase applies the same rector analysis methodology as Phase 2 (see **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**), but targets `BrandEmbassy/platform-backend` itself.

#### Step 0 — Pull in updated first-party dependencies

Phase 2 widened and tagged all first-party dependencies, but platform-backend's `composer.lock` still pins the old versions. Before any rector analysis or code changes, the lock file must be regenerated so platform-backend resolves the newly tagged packages.

**Step 0a — Create a feature branch:**

Create the branch via GitHub MCP or `gh` CLI:

```bash
gh api repos/BrandEmbassy/platform-backend/git/refs \
  -f ref="refs/heads/JIRA_TICKET_ID-update-first-party-deps" \
  -f sha="$(gh api repos/BrandEmbassy/platform-backend/git/ref/heads/master --jq '.object.sha')"
```

**Step 0b — Trigger the Composer Update workflow on that branch:**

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

**Step 0c — Create a PR and wait for user confirmation:**

Create a PR from `JIRA_TICKET_ID-update-first-party-deps` targeting `master`:

Title format: `JIRA_TICKET_ID chore: update first-party dependency versions for PHP PHP_TARGET`

Present the PR to the user. This is a lock-file-only change — all existing CI jobs must pass on PHP_SOURCE. **Do not proceed to Step 1 until the user confirms this PR has been merged.**

#### Step 1 — Run rector and analyze output

Follow the instructions in **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**:
- Trigger the "PHP Upgrade Rector Proposals" workflow on `BrandEmbassy/platform-backend`
- Retrieve the rector dry-run output
- Analyze every diff using the Category A / Category B classification

Given the size of platform-backend, expect a significantly larger rector output than individual packages. Take extra care to analyze every diff — do not skip or batch-approve changes.

#### Step 2 — Prepare the PR

Create a single PR on `BrandEmbassy/platform-backend` containing only the Category A breaking-change fixes identified in Step 1. Do NOT apply Category B beautifications.

Do **not** update the `composer.json` PHP constraint in this phase — we are only preparing the code for compatibility, not declaring support for PHP_TARGET yet. That will happen in a later phase.

For each file with Category A changes, read the current contents via GitHub MCP and collect all corrected files, then push them in a single commit:

```
mcp__github__push_files(owner="BrandEmbassy", repo="platform-backend",
  branch="JIRA_TICKET_ID-php-PHP_TARGET-compatibility",
  files=[{path: "<file1>", content: "<content1>"}, ...],
  message="JIRA_TICKET_ID fix: PHP PHP_TARGET compatibility")

mcp__github__create_pull_request(owner="BrandEmbassy", repo="platform-backend",
  title="JIRA_TICKET_ID fix: PHP PHP_TARGET compatibility",
  head="JIRA_TICKET_ID-php-PHP_TARGET-compatibility",
  base="master",
  body="...")
```

#### Step 3 — Wait for user confirmation

Present the PR to the user. Stress the following:

**Before merging:**
- **All existing CI jobs must pass.** The PR is running on PHP_SOURCE (the origin version) — every quality check (PHPStan, PHPUnit, ECS, etc.) must be green. This is critical because the code will be deployed on PHP_SOURCE first and must not regress.

**After merging, before proceeding to Phase 4:**
- Suggest the user coordinates **end-to-end / integration / smoke tests** with the QA team. The changes are backwards-compatible on PHP_SOURCE, but the scope may warrant broader validation beyond unit tests and static analysis.

This phase is considered **finished** once the user confirms the PR has been merged and any additional validation is complete.
