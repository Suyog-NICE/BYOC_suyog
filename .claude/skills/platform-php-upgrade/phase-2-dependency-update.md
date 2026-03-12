### Phase 2: Dependency Update

> Update all first-party packages to be compatible with PHP_TARGET while remaining backwards-compatible with PHP_SOURCE.

This phase has high potential for parallelization — each standalone package and the services-monorepo can be worked on independently.

#### Overview

For each first-party package identified in Phase 0, we need to:
1. Run rector to discover what code changes the target PHP version requires
2. Carefully filter the rector output to only apply **breaking change fixes** (not beautifications)
3. Ensure CI runs quality checks on PHP_TARGET as well
4. If the package failed Phase 1 (constraint too narrow), update `composer.json`
5. Create a PR per package (or one PR for the entire monorepo)

#### Step 1 — Run rector and analyze output

For each **standalone first-party package** (Phase 0 list 1) and for **services-monorepo** (covering all Phase 0 list 2 packages at once), follow the instructions in **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**:
- Trigger the "PHP Upgrade Rector Proposals" workflow (can be done in parallel for all packages)
- Retrieve the rector dry-run output
- Analyze every diff using the Category A / Category B classification

#### Step 2 — Prepare the PR for each package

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

Title format: `fix: PHP PHP_TARGET compatibility`

#### Step 3 — Wait for user confirmation

Present the full list of PRs to the user. This phase is considered **finished** only once the user has confirmed that all package PRs have been merged.

**IMPORTANT — Remind the user:** After merging each PR, the user must **tag a new version** of every updated library. Without a new tag, `composer update` in platform-backend will not be able to see the merged changes. For the monorepo, the user must trigger the monorepo split/release process.
