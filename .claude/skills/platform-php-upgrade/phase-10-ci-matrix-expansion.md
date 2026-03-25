## Phase 10: CI Matrix Expansion

> Verify that platform-backend compiles and passes all quality checks on PHP_TARGET by expanding GitHub Actions CI to run on both versions.

**Execution**: Run this phase in **1 subagent**. It reads all workflow files, determines which jobs to expand, creates the PR. The orchestrator presents the summary and waits for user confirmation.

This phase creates a single PR on `BrandEmbassy/platform-backend` that widens the PHP constraint and adds PHP_TARGET to the CI matrix for all relevant GitHub Actions workflows. This is the definitive compatibility gate — if platform-backend's full test suite passes on PHP_TARGET here, the runtime switch in later phases is safe.

### Step 1 — Widen constraint and expand CI

Follow the instructions in **[shared-constraint-widening-rules.md](shared-constraint-widening-rules.md)** to widen `require.php` in `composer.json` and expand CI workflow matrices. Read files from `master`.

### Step 2 — Create the PR

Push all changes (composer.json constraint update + workflow file modifications) in a single commit via GitHub MCP, then create the PR:

```
mcp__github__push_files(owner="BrandEmbassy", repo="platform-backend",
  branch="JIRA_TICKET_ID-php-PHP_TARGET-ci-matrix",
  files=[{path: "composer.json", content: "..."}, {path: ".github/workflows/...", content: "..."}, ...],
  message="JIRA_TICKET_ID ci: add PHP PHP_TARGET to CI matrix")

mcp__github__create_pull_request(owner="BrandEmbassy", repo="platform-backend",
  title="JIRA_TICKET_ID ci: add PHP PHP_TARGET to CI matrix",
  head="JIRA_TICKET_ID-php-PHP_TARGET-ci-matrix",
  base="master",
  body="...")
```

### Step 3 — Present summary and wait for user confirmation

Present the user with:

**Summary of extended CI jobs:**
For each workflow file modified, list:
- Workflow name and file path
- Which jobs were expanded
- What PHP versions they now run on

**Remind the user:**
- **All CI jobs must pass on both PHP_SOURCE and PHP_TARGET** before merging. Failures on PHP_TARGET must be fixed within this PR.
- This is the last gate before infrastructure changes — incompatibilities caught here are far cheaper to fix than after switching the runtime.

**Completion:** The user confirms the PR has been merged with all CI jobs green on both versions.
