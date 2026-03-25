## Phase 9: Platform Backend Rector Fixes

> Apply Category A rector fixes to platform-backend itself.

**Execution**: Run this phase in **1 subagent**. It triggers the rector workflow, classifies diffs using the Phase 5 cache, and creates a PR with applicable fixes. The orchestrator presents the PR and coordinates QA before proceeding.

This phase applies the same rector analysis methodology as Phase 6 (see **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**), but targets `BrandEmbassy/platform-backend`. Given the size of platform-backend, expect a significantly larger rector output than individual packages.

### Step 1 — Run rector and analyze output

Follow the instructions in **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**:
- Trigger the "PHP Upgrade Rector Proposals" workflow on `BrandEmbassy/platform-backend`
- Retrieve the rector dry-run output
- Classify every diff using the Phase 5 cache (`rector-rules-cache.json`), checking each rule's `category` and `min_php` against platform-backend's `require.php` minimum

Take extra care to analyze every diff — do not skip or batch-approve changes.

### Step 2 — Prepare the PR

Create a single PR on `BrandEmbassy/platform-backend` containing only the applicable Category A fixes. Do NOT apply Category B beautifications.

Do **not** update the `composer.json` PHP constraint in this phase — we are only preparing the code for compatibility, not declaring support for PHP_TARGET yet. That will happen in Phase 10.

For each file with applicable changes, read the current contents via GitHub MCP and collect all corrected files, then push them in a single commit:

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

### Step 3 — Wait for user confirmation

Present the PR to the user. Stress the following:

**Before merging:**
- **All existing CI jobs must pass.** The PR is running on PHP_SOURCE — every quality check (PHPStan, PHPUnit, ECS, etc.) must be green. This is critical because the code will be deployed on PHP_SOURCE first and must not regress.

**After merging, before proceeding to Phase 10:**
- Suggest the user coordinates **end-to-end / integration / smoke tests** with the QA team. The changes are backwards-compatible on PHP_SOURCE, but the scope may warrant broader validation beyond unit tests and static analysis.

**Completion:** The user confirms the PR has been merged and any additional validation is complete.
