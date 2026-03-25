## Phase 6: Dependency Rector Fixes

> Apply backwards-compatible rector fixes to all first-party packages. Parallelized per repository — no tier ordering needed.

**Execution**: Spawn **N subagents in parallel** — 1 per standalone repo + 1 for all monorepo-split packages. Each subagent handles one repo end-to-end (trigger rector, download output, classify diffs, apply changes, create PR). The orchestrator collects results, aggregates the skipped-A report, checks HALT conditions, and presents everything to the user.

This phase does not change `composer.json` constraints, so it does not affect installability of any package. All packages can be processed in parallel regardless of tier.

### Step 1 — Load inputs

- **Phase 5 rule cache** (`rector-rules-cache.json`): the pre-classified rule lookup table
- **Phase 3 first-party list**: each package's `target_ref`, `type` (standalone/monorepo-split), `working_repository`, and `php_constraint`

Extract each library's minimum PHP version from its `php_constraint` field (e.g. `^8.2` → `8.2`, `>=7.4 <9.0` → `7.4`, `~8.2.0` → `8.2`). This is used to decide whether a Category A rule can be applied to that library.

### Step 2 — Spawn subagents (one per repository)

Spawn one subagent per standalone repository, plus one subagent for all monorepo-split packages (batched into a single `BrandEmbassy/services-monorepo` PR).

Each subagent receives:
- The rule cache from Phase 5
- The list of packages it owns (with `target_ref` and minimum PHP version)
- The JIRA_TICKET_ID and PHP_TARGET for branch/commit naming

Each subagent executes Steps 3–5 below independently.

### Step 3 — Run rector (per subagent)

Follow the instructions in **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)** to trigger and retrieve the rector output:

- Trigger the "PHP Upgrade Rector Proposals" workflow on `target_ref`
- Wait for completion and download the `rector-proposals` artifact
- Parse the rector output: for each diff, extract the `Applied rules:` list

### Step 4 — Classify and filter diffs (per subagent)

For each diff in the rector output, look up every applied rule in the rule cache. Follow the classification logic in **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**.

If a diff has multiple applied rules and some should be applied while others should be skipped, you must manually separate the changes: apply only the lines introduced by the applicable rules and revert the lines from the skipped rules. This is necessary because a skipped Category B rule might use syntax specific to a newer PHP version, which would break backwards-compatibility.

### Step 5 — Create PR (per subagent)

If there are diffs to apply:

1. Create a feature branch from `target_ref`:
   ```
   Branch name: JIRA_TICKET_ID-php-PHP_TARGET-rector-fixes
   ```

2. For each file with applicable diffs, read the current file from `target_ref` via GitHub MCP, apply the Category A changes, and collect all files.

3. Push all changes in a single commit:
   ```
   mcp__github__push_files(owner="BrandEmbassy", repo="<repo>",
     branch="JIRA_TICKET_ID-php-PHP_TARGET-rector-fixes",
     files=[...],
     message="JIRA_TICKET_ID fix: PHP PHP_TARGET backwards-compatible rector fixes")
   ```

4. Create the PR with base = `target_ref`.

   **Forked repos:** See General Instructions in SKILL.md.

   ```
   mcp__github__create_pull_request(owner="BrandEmbassy", repo="<repo>",
     title="JIRA_TICKET_ID fix: PHP PHP_TARGET rector fixes",
     head="JIRA_TICKET_ID-php-PHP_TARGET-rector-fixes",
     base="<target_ref>",
     body="...")
   ```

For monorepo-split packages, batch all changes across all packages in the tier into a single PR on `BrandEmbassy/services-monorepo`.

If there are no diffs to apply (all rules were Category B or skipped A), report "no changes needed" for this repository.

### Step 6 — Collect results and present

After all subagents complete, collect and present to the user:

**PRs created:**
List each PR with repository name and URL.

**Skipped Category A rules report:**
For each skipped rule across all packages:
```
Package: brandembassy/some-package
  Rule: RoundingModeEnumRector
  Rule min_php: 8.4 | Library min_php: 8.2
  Reason: Rounding mode constants deprecated in 8.4; replacement enum only exists in 8.4+
```

**HALT condition — removed language features:**

Check every skipped Category A rule: if the rule fixes a feature that PHP_TARGET has **removed entirely** (i.e., the unfixed code would cause a fatal error on PHP_TARGET, not just a deprecation warning), and it was skipped because `min_php` > library's minimum PHP, then this library **will break on PHP_TARGET** after constraint widening.

If any such rules exist: **HALT the skill.** Present the full list to the user with an explanation:
- The library's `require.php` minimum is too low to accept the fix
- The unfixed code will cause fatal errors on PHP_TARGET (not just deprecation warnings)
- The user must resolve this manually (e.g., bump the library's minimum PHP, or apply an alternative fix)

Skipped rules that only cause **deprecation warnings** on PHP_TARGET (e.g. `RoundingModeEnumRector` — old constants are deprecated in 8.4 but still work) should be reported to the user but do **not** trigger a HALT. The code still runs.

Do not proceed to Phase 7 until the user confirms all HALT conditions are resolved.

### Step 7 — Confirm completion

**Completion:**
1. All PRs have been merged
2. A new version tag has been created for every updated package
3. For monorepo packages: the split/release process has been triggered and the user has manually tagged a release where applicable
4. All HALT conditions (if any) have been resolved
