## Phase 3: Dependency Maintenance Branch Analysis

> Determine which git branch to work on for each first-party dependency.

**Execution**: Run this phase in **1 subagent** that gathers all version data (release queries, composer.json reads) for every library and returns the list with "decision needed" flags. The **orchestrator** then prompts the user for each flagged library (upgrade vs stay on current major) and fills in the `target_ref`.

Platform-backend doesn't always use the latest version of every dependency. Some packages are locked to older major versions or dev-branches. This phase adds a `target_ref` to each first-party package — the git branch that all subsequent phases (rector analysis, PRs, CI changes) must target for that package.

### Step 1 — Resolve target ref per package

For each first-party package in the Phase 1 dependency artifact (`organized-dependencies.json`), inspect its `version` field and determine the `target_ref`:

**Case A — Dev-branch constraint** (version starts with `dev-`, e.g. `dev-opensearch`):
- `target_ref` = the branch name after stripping the `dev-` prefix (e.g. `opensearch`)
- No user prompt needed — the branch is explicit in the constraint
- Verify the branch exists:
  ```bash
  gh api repos/BrandEmbassy/<repo>/branches/<branch> --jq .name
  ```

**Case B — Platform-backend uses an older major version than the latest** (e.g. locked at `3.4.5` but latest release is `4.1.2`):
1. Extract the locked major version from the artifact (e.g. `3` from `3.4.5`)
2. Query the repo's latest release:
   ```bash
   gh release view --repo BrandEmbassy/<repo> --json tagName -q .tagName
   ```
   If no releases exist, fall back to:
   ```bash
   gh api repos/BrandEmbassy/<repo>/tags --jq '.[0].name'
   ```
3. Extract the latest major version (e.g. `4` from `4.1.2`)
4. **If same major** → `target_ref` = default branch (skip to Case C)
5. **If different major** → a newer major exists on the default branch than what platform-backend uses. Check whether upgrading is even an option:
   - Read `composer.json` from the default branch — has `require.php` dropped support for PHP_SOURCE?
   - **If PHP_SOURCE is no longer supported**: upgrading to the newer major is not an option due to backwards-incompatibility. Inform the user and ask for a maintenance branch name directly.
   - **If PHP_SOURCE is still supported**: prompt the user to choose:

   - **A. Upgrade to newer major** — the user will update platform-backend's `composer.json` constraint to allow the new major version. `target_ref` = default branch.
   - **B. Stay on current major** — a maintenance branch is needed (e.g. `3.x` or `release/3.x`). Ask the user for the branch name. Check if it already exists:
     ```bash
     gh api repos/BrandEmbassy/<repo>/branches --jq '.[].name' | grep -E '^(release/)?<locked_major>\.'
     ```
     If it exists, `target_ref` = that branch. If not, inform the user that a maintenance branch must be created from the last `<locked_major>.x` tag before proceeding.

**Case C — Locked and latest are on the same major** (e.g. locked at `3.4.5`, latest release is `3.5.0`):
- `target_ref` = default branch (no change needed)

Add the resolved `target_ref` to each package's record in the first-party list.

### Step 2 — Present and confirm

Present both lists (first-party with all columns including `target_ref`, and third-party) to the user. Highlight any packages where `target_ref` differs from the default branch.

These are the authoritative inputs for all subsequent phases.

**Completion:** The user confirms the lists, upgrade tiers, and target refs are correct.
