### Phase 0: Dependency Analysis

> Build the authoritative dependency map that all subsequent phases rely on.

This phase produces three categorized lists of platform-backend's PHP dependencies. Later phases must use these lists as their source of truth — no re-discovery needed.

#### Step 1 — Trigger the PHP Dependency List workflow

The **PHP Dependency List** workflow on `BrandEmbassy/platform-backend` runs `composer show` and outputs a JSON list of all resolved packages (including transitive dependencies).

```bash
gh workflow run "PHP Dependency List" \
  --repo BrandEmbassy/platform-backend
```

Wait for it to complete, then download the artifact:

```bash
# Find the run
gh run list --repo BrandEmbassy/platform-backend --workflow="PHP Dependency List" --limit 1

# Wait for completion
gh run watch <run-id> --repo BrandEmbassy/platform-backend

# Download the dependency list artifact
gh run download <run-id> --repo BrandEmbassy/platform-backend \
  --name dependency-list
```

The downloaded file `dependency-list/dependency-list.json` contains a JSON object with an `installed` array. Each entry has:
- `name` — composer package name
- `direct-dependency` — whether it's in platform-backend's `composer.json` (true) or transitive (false)
- `source` — GitHub repository URL
- `version` — resolved version
- `description` — package description
- `abandoned` — whether the package is marked abandoned

#### Step 2 — Identify monorepo read-only splits

Fetch the directory listings of `libraries/` and `services/` from `BrandEmbassy/services-monorepo`:

```bash
gh api repos/BrandEmbassy/services-monorepo/contents/libraries --jq '.[].name'
gh api repos/BrandEmbassy/services-monorepo/contents/services --jq '.[].name'
```

The composer package name for each directory is `brandembassy/<directory-name>`. Any `brandembassy/*` dependency matching one of these directories is a **read-only split** — its source lives in the monorepo; the standalone repo is a read-only mirror.

#### Step 3 — Categorize all dependencies into three lists

Go through every entry in the `installed` array and categorize:

1. **First-party standalone** (`brandembassy/*` packages that are NOT in services-monorepo):
   These have their own repositories that we can directly modify.
   Record: package name, version, direct-dependency flag, source repo URL.

2. **First-party monorepo splits** (`brandembassy/*` packages that ARE in services-monorepo):
   These must be modified in `BrandEmbassy/services-monorepo` under `libraries/<name>` or `services/<name>`.
   Record: package name, version, direct-dependency flag, monorepo path.

3. **Third-party** (everything else):
   Record: package name, version, direct-dependency flag.

#### Step 4 — Compute the widen-order dependency waves

Trigger the **PHP Composer Upgrade Order** workflow on `BrandEmbassy/github-actions` in **widen** mode to determine the order in which first-party packages must have their PHP constraints widened:

```bash
gh workflow run "PHP Composer Upgrade Order" \
  --repo BrandEmbassy/github-actions \
  --field widen=true
```

Wait for the run to complete, then download the artifact:

```bash
# Find the latest run
gh run list --repo BrandEmbassy/github-actions \
  --workflow="PHP Composer Upgrade Order" --limit 1

# Wait for it (use the run ID from above)
gh run watch <run-id> --repo BrandEmbassy/github-actions

# Download the JSON artifact
gh run download <run-id> --repo BrandEmbassy/github-actions \
  --name upgrade-order-widen
```

Tier 1 contains the deepest dependencies (those other packages depend on), which must be widened **first**. Each subsequent tier can only proceed after all previous tiers are merged and tagged.

The downloaded file is `upgrade-order-widen.json`. Do not commit it — it is a runtime artifact.

#### Step 5 — Present and confirm

Present all three categorized lists **and** the widen-order tiers to the user. These are the authoritative inputs for all subsequent phases.

This phase is considered **finished** once the user confirms the categorized lists and widen-order tiers are correct.
