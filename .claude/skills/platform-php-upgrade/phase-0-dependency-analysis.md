### Phase 0: Dependency Analysis

> Build the authoritative dependency map that all subsequent phases rely on.

This phase produces three categorized lists of platform-backend's PHP dependencies **and** their widen-order upgrade tiers. Later phases must use these as their source of truth — no re-discovery needed.

The data comes from a single workflow that runs `composer install` on platform-backend and then analyzes `composer.lock` — the authoritative source of resolved versions and inter-dependency relationships.

#### Step 1 — Trigger the PHP Organize Dependencies workflow

The **PHP Organize Dependencies** workflow on `BrandEmbassy/platform-backend` installs dependencies, parses `composer.lock`, builds the intra-org dependency graph, and computes widen-order tiers.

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
  - `version` — the locked/resolved version
  - `direct_dependency` — whether it's in platform-backend's `composer.json`
  - `source` — GitHub repository URL
  - `php_constraint` — the package's PHP version constraint
  - `requires_first_party` — other `brandembassy/*` packages this package depends on
  - `required_by_first_party` — other `brandembassy/*` packages that depend on this one
  - `tier` — the widen-order tier number (tier 1 = deepest dependencies, widen first)
- `tiers` — grouped view: `tier_1`, `tier_2`, etc. with package name lists
- `third_party` — all non-`brandembassy/*` packages with version and direct-dependency flag
- `total_packages`, `total_first_party`, `total_third_party`, `total_tiers` — summary counts

Do not commit this file — it is a runtime artifact.

#### Step 2 — Identify monorepo read-only splits

Fetch the directory listings of `libraries/` and `services/` from `BrandEmbassy/services-monorepo`:

```bash
gh api repos/BrandEmbassy/services-monorepo/contents/libraries --jq '.[].name'
gh api repos/BrandEmbassy/services-monorepo/contents/services --jq '.[].name'
```

The composer package name for each directory is `brandembassy/<directory-name>`. Any `brandembassy/*` dependency matching one of these directories is a **read-only split** — its source lives in the monorepo; the standalone repo is a read-only mirror.

#### Step 3 — Categorize first-party packages

Cross-reference the `packages` map from the artifact with the monorepo split list to produce three categorized lists:

1. **First-party standalone** (`brandembassy/*` packages that are NOT in services-monorepo):
   These have their own repositories that we can directly modify.
   Record: package name, version, tier, direct-dependency flag, source repo URL.

2. **First-party monorepo splits** (`brandembassy/*` packages that ARE in services-monorepo):
   These must be modified in `BrandEmbassy/services-monorepo` under `libraries/<name>` or `services/<name>`.
   Record: package name, version, tier, direct-dependency flag, monorepo path.

3. **Third-party** (from the `third_party` section of the artifact):
   Record: package name, version, direct-dependency flag.

The widen-order tiers are already computed and embedded in the artifact. Tier 1 contains the deepest dependencies (those other packages depend on), which must be widened **first**. Each subsequent tier can only proceed after all previous tiers are merged and tagged.

#### Step 4 — Present and confirm

Present all three categorized lists **and** the widen-order tiers to the user. These are the authoritative inputs for all subsequent phases.

This phase is considered **finished** once the user confirms the categorized lists and widen-order tiers are correct.
