## Phase 7: Dependency Constraint Widening & CI Expansion

> Widen PHP version constraints and expand CI matrices for all first-party packages, tier-by-tier in dependency order.

**Execution**: Spawn **N subagents per tier** — 1 per standalone repo + 1 for monorepo-split packages in that tier. All subagents within a tier run in parallel. Each subagent handles one repo end-to-end (read composer.json, widen constraint, read CI workflows, expand matrix, create PR). The orchestrator waits for all subagents in the current tier to finish, prompts the user for merge+tag confirmation, then spawns the next tier's subagents.

Unlike Phase 6 (rector fixes), constraint widening **must** follow tier order: a package cannot widen its `require.php` until all packages it depends on have already widened theirs and released a new tag. Otherwise `composer update` would fail — the dependency still claims it doesn't support PHP_TARGET.

### Step 1 — Load inputs

- **Phase 3 first-party list**: each package's tier, `target_ref`, `type`, `working_repository`, `php_constraint`
- **Phase 1 tier structure**: `tier_1`, `tier_2`, etc. from `organized-dependencies.json`

Process tiers sequentially starting from tier 1. Within each tier, packages can be processed in parallel.

### Step 2 — For each package in the current tier

**2a. Widen `require.php` and expand CI:**

Follow the instructions in **[shared-constraint-widening-rules.md](shared-constraint-widening-rules.md)** to widen the `require.php` constraint and expand CI workflows. Read `composer.json` and `.github/workflows/` from `target_ref`.

**2b. Create the PR:**

**Forked repos:** See General Instructions in SKILL.md.

Collect all changes (composer.json + workflow files) and push in a single commit:

```
mcp__github__push_files(owner="BrandEmbassy", repo="<repo>",
  branch="JIRA_TICKET_ID-php-PHP_TARGET-widen-constraint",
  files=[...],
  message="JIRA_TICKET_ID feat: widen PHP constraint to include PHP_TARGET")

mcp__github__create_pull_request(owner="BrandEmbassy", repo="<repo>",
  title="JIRA_TICKET_ID feat: PHP PHP_TARGET constraint widening",
  head="JIRA_TICKET_ID-php-PHP_TARGET-widen-constraint",
  base="<target_ref>",
  body="...")
```

For monorepo-split packages within the same tier, batch all changes into a single PR on `BrandEmbassy/services-monorepo`.

### Step 3 — Wait for tier completion

Present the list of PRs for the current tier. This tier is done only when the user confirms all three conditions:

1. **All PRs in this tier are merged**
2. **A new version tag has been created** for every updated package
   - If `target_ref` is a maintenance branch, the tag must be created from that branch
   - If `target_ref` is a dev-branch, tagging may not apply — dev-branch dependencies resolve from branch HEAD. Confirm the PR is merged into the target branch.
3. **For monorepo packages**: the split/release process has been triggered and the user has manually tagged a release where applicable

**Do not proceed to the next tier until all three conditions are confirmed.**

### Step 4 — Repeat for all tiers

After all tiers are processed, confirm with the user that every first-party dependency now:
- Has its `require.php` covering PHP_TARGET
- Has CI running on PHP_TARGET

**Completion:** The user confirms all tiers are merged, tagged, and every first-party dependency supports PHP_TARGET.
