## Phase 1: Dependency Order Analysis

> Trigger the dependency analysis workflow and download the authoritative dependency map.

**Execution**: Run this phase in **1 subagent**. It triggers a workflow, downloads the artifact, and returns the parsed JSON to the orchestrator. The orchestrator presents the tier structure to the user for confirmation.

This phase produces the `organized-dependencies.json` artifact that all subsequent phases rely on. It contains first-party (`brandembassy/*`) dependencies grouped into upgrade tiers, and a separate list of third-party dependencies.

Tiers represent the order in which packages must be upgraded: tier 1 contains packages with no first-party dependencies (upgrade these first), tier 2 contains packages that only depend on tier 1, and so on. Each tier can only be upgraded after all previous tiers are merged and tagged.

The data comes from a single workflow that runs `composer install` on platform-backend and then analyzes `composer.lock` — the authoritative source of resolved versions and dependency relationships.

### Step 1 — Trigger the PHP Organize Dependencies workflow

The **PHP Organize Dependencies** workflow on `BrandEmbassy/platform-backend` installs dependencies, parses `composer.lock`, builds the dependency graph between `brandembassy/*` packages, and groups them into upgrade tiers.

```bash
gh workflow run "PHP Organize Dependencies" \
  --repo BrandEmbassy/platform-backend
```

Wait for it to complete, then download the artifact:

```bash
# Find the run
gh run list --repo BrandEmbassy/platform-backend \
  --workflow="PHP Organize Dependencies" --limit 1

# Wait for completion
gh run watch <run-id> --repo BrandEmbassy/platform-backend

# Download the artifact
gh run download <run-id> --repo BrandEmbassy/platform-backend \
  --name organized-dependencies
```

The downloaded file `organized-dependencies/organized-dependencies.json` contains:

- `packages` — a map of all first-party (`brandembassy/*`) packages, each with:
  - `version` — the locked/resolved version (semver tag like `3.4.5`, or `dev-<branch>` for branch constraints)
  - `direct_dependency` — whether it's in platform-backend's `composer.json`
  - `source` — GitHub repository URL
  - `php_constraint` — the package's PHP version constraint
  - `requires_first_party` — other `brandembassy/*` packages this package depends on
  - `required_by_first_party` — other `brandembassy/*` packages that depend on this one
  - `tier` — the upgrade tier number (tier 1 = no first-party dependencies, upgrade first)
- `tiers` — grouped view: `tier_1`, `tier_2`, etc. with package name lists
- `third_party` — all non-`brandembassy/*` packages with version and direct-dependency flag
- `total_packages`, `total_first_party`, `total_third_party`, `total_tiers` — summary counts

Do not commit this file — it is a runtime artifact.

### Step 2 — Present and confirm

Present the upgrade tiers and the third-party dependency list to the user. The tier structure determines the order of work in later phases.

**Completion:** The user confirms the tier structure and third-party list are correct.
