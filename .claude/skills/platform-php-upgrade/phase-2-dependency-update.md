### Phase 2: Dependency Update

> Update all first-party packages to be compatible with PHP_TARGET while remaining backwards-compatible with PHP_SOURCE.

This phase uses the **widen-order waves** from Phase 0 (`upgrade-order-widen.json`) to process packages in the correct dependency order. Within each wave, packages can be worked on in parallel. Between waves, the user must confirm all PRs are merged and new tags released before proceeding.

#### Overview

For each first-party package identified in Phase 0, we need to:
1. Run rector to discover what code changes the target PHP version requires
2. Carefully filter the rector output to only apply **breaking change fixes** (not beautifications)
3. Ensure CI runs quality checks on PHP_TARGET as well
4. If the package failed Phase 1 (constraint too narrow), update `composer.json`
5. Create a PR per package (or one PR for the entire monorepo)

#### Step 0 — Load the widen-order waves

Read `upgrade-order-widen.json` (downloaded in Phase 0, Step 4). The JSON contains tiers keyed as `tier_1`, `tier_2`, etc., where tier 1 contains the deepest dependencies that must be widened first.

Cross-reference the widen-order tiers with the Phase 0 categorized lists to determine which packages in each tier are first-party standalone vs. monorepo splits vs. third-party (third-party packages can be skipped).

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
Clone the repo, create a feature branch, and apply only the breaking-change fixes. Do NOT apply Category B changes.

**2b. Update `composer.json` PHP constraint (if needed):**
If this package was listed as failing in Phase 1 (its PHP version constraint doesn't include PHP_TARGET), update the `require.php` constraint to cover both PHP_SOURCE and PHP_TARGET. For example:
- `"^8.2"` already covers `8.2`, `8.3`, `8.4` — no change needed
- `"~8.2.0"` only covers `8.2.x` — widen to `"~8.2.0 || ~8.3.0 || ~8.4.0"` or `"^8.2"` as appropriate

The constraint must still support PHP_SOURCE.

**2c. Expand CI to run on PHP_TARGET:**
Inspect the package's GitHub Actions workflow files (typically `.github/workflows/`). Look for PHP version matrices or hardcoded PHP versions used for quality checks (PHPStan, PHPUnit, ECS, Rector, etc.).

If PHP_TARGET is not already included in the CI matrix, add it so that all quality checks run on both PHP_SOURCE and PHP_TARGET. This ensures the package stays green on both versions going forward.

**2d. Create the PR:**
Create one PR per standalone package. For monorepo packages, create a single PR on `BrandEmbassy/services-monorepo` covering all monorepo-split packages.

Title format: `JIRA_TICKET_ID fix: PHP PHP_TARGET compatibility`

#### Step 3 — Wait for user confirmation before next wave

Present the list of PRs for the current wave to the user. This wave is considered **finished** only once the user has confirmed all three conditions:

1. **All PRs in this wave have been merged**
2. **A new version tag has been created** for every updated package (without a new tag, downstream packages in the next wave won't resolve the updated constraint via `composer update`)
3. For monorepo packages: the monorepo split/release process has been triggered

**Do not proceed to the next wave until all three conditions are confirmed.**

After all waves are processed, confirm with the user that every first-party dependency now supports PHP_TARGET. This phase is complete.
