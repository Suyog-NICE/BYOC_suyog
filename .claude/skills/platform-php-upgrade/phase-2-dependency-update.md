### Phase 2: Dependency Update

> Update all first-party packages to be compatible with PHP_TARGET while remaining backwards-compatible with PHP_SOURCE.

This phase uses the **widen-order waves** from Phase 0 (`organized-dependencies.json`) to process packages in the correct dependency order. Within each wave, packages can be worked on in parallel. Between waves, the user must confirm all PRs are merged and new tags released before proceeding.

#### Step 0 — Load the widen-order waves

Read `organized-dependencies.json` (downloaded in Phase 0, Step 1). The `tiers` section contains tiers keyed as `tier_1`, `tier_2`, etc., where tier 1 contains the deepest dependencies that must be widened first. Each package in the `packages` section has its `tier` number, along with metadata like `source`, `version`, `php_constraint`, and `direct_dependency`.

Use the Phase 0 categorized lists to determine which packages in each tier are first-party standalone vs. monorepo splits vs. third-party (third-party packages can be skipped).

Process each wave sequentially, starting from tier 1. For each wave, execute Steps 1 and 2 below, then wait for user confirmation (Step 3) before moving to the next wave.

#### Step 1 — Run rector and analyze output

For each **standalone first-party package** in this wave, follow the instructions in **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**:
- Trigger the "PHP Upgrade Rector Proposals" workflow (can be done in parallel for all packages in this wave)
- Retrieve the rector dry-run output
- Analyze every diff using the Category A / Category B classification

For **monorepo-split packages** in this wave, the rector workflow and all changes are made in the `BrandEmbassy/services-monorepo` repository (the standalone repos are read-only mirrors). Trigger the workflow on `services-monorepo` and batch all monorepo-split changes from this wave into a single PR there.

#### Step 2 — Prepare the PR for each package in this wave

For each package that has Category A changes (or needs constraint/CI updates), create a single PR containing:

**2a. Apply only Category A rector changes:**
For each file with Category A changes, use GitHub MCP to read the current file contents and push the corrected version. Do NOT apply Category B changes.

```
# Read current file
mcp__github__get_file_contents(owner="BrandEmbassy", repo="<repo>", path="<file-path>")

# Push the corrected file to a new feature branch
mcp__github__create_or_update_file(owner="BrandEmbassy", repo="<repo>",
  path="<file-path>", content="<corrected-content>",
  message="JIRA_TICKET_ID fix: PHP PHP_TARGET compatibility in <file>",
  branch="JIRA_TICKET_ID-php-PHP_TARGET-compatibility")
```

If multiple files need changes in the same repo, use `mcp__github__push_files` to commit them all at once:

```
mcp__github__push_files(owner="BrandEmbassy", repo="<repo>",
  branch="JIRA_TICKET_ID-php-PHP_TARGET-compatibility",
  files=[{path: "<file1>", content: "<content1>"}, {path: "<file2>", content: "<content2>"}],
  message="JIRA_TICKET_ID fix: PHP PHP_TARGET compatibility")
```

The first push to a new branch name creates the branch automatically from the repo's default branch.

**2b. Update `composer.json` PHP constraint (if needed):**
If this package failed Phase 1 (constraint doesn't include PHP_TARGET), widen `require.php` to cover both PHP_SOURCE and PHP_TARGET (e.g. `"~8.2.0"` → `"^8.2"`). The constraint must still support PHP_SOURCE. Include in the same `push_files` call as Step 2a.

**2c. Expand CI to run on PHP_TARGET:**

```
mcp__github__get_file_contents(owner="BrandEmbassy", repo="<repo>", path=".github/workflows")
```

For each workflow with PHP version matrices or hardcoded PHP versions for quality checks, add PHP_TARGET so checks run on both versions. Include workflow file updates in the same `push_files` call.

**2d. Create the PR:**
Create one PR per standalone package. For monorepo packages, create a single PR on `BrandEmbassy/services-monorepo` covering all monorepo-split packages.

```
mcp__github__create_pull_request(owner="BrandEmbassy", repo="<repo>",
  title="JIRA_TICKET_ID fix: PHP PHP_TARGET compatibility",
  head="JIRA_TICKET_ID-php-PHP_TARGET-compatibility",
  base="master",
  body="...")
```

#### Step 3 — Wait for user confirmation before next wave

Present the list of PRs for the current wave to the user. This wave is considered **finished** only once the user has confirmed all three conditions:

1. **All PRs in this wave have been merged**
2. **A new version tag has been created** for every updated package (without a new tag, downstream packages in the next wave won't resolve the updated constraint via `composer update`)
3. For monorepo packages: the monorepo split/release process has been triggered

**Do not proceed to the next wave until all three conditions are confirmed.**

After all waves are processed, confirm with the user that every first-party dependency now supports PHP_TARGET.

This phase is considered **finished** once the user confirms all waves are merged, tagged, and every first-party dependency supports PHP_TARGET.
