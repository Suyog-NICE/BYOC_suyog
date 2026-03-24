### Phase 1: Dependency Compatibility Check

> Determine whether all PHP dependencies of platform-backend can be installed on PHP_TARGET.

This phase uses a dry-run `composer update` with the platform PHP version overridden to PHP_TARGET, revealing incompatible dependencies. The results are categorized using the Phase 0 `organized-dependencies.json` artifact.

#### Step 1 — Trigger the workflow

Trigger the **PHP Upgradability Check** workflow on `BrandEmbassy/platform-backend`:

```bash
gh workflow run "PHP Upgradability Check" \
  --repo BrandEmbassy/platform-backend \
  --field php_version="<PHP_TARGET>"
```

#### Step 2 — Find and watch the run

```bash
# List latest run to get the run ID
gh run list --repo BrandEmbassy/platform-backend --workflow="PHP Upgradability Check" --limit 1

# Watch until completion
gh run watch <run-id> --repo BrandEmbassy/platform-backend
```

#### Step 3 — Read the results

```bash
gh run view <run-id> --repo BrandEmbassy/platform-backend
```

The ANNOTATIONS section of the output contains the composer dependency resolution errors. Each problem block lists the package, its version constraints, and why it's incompatible.

#### Step 4 — Categorize failures using Phase 0 data

- **Workflow succeeded**: All dependencies are already compatible with PHP_TARGET. Phase 1 is done.
- **Workflow failed**: Parse the composer errors from the annotations. For each incompatible package, look it up in the Phase 0 `organized-dependencies.json` artifact and categorize:

**First-party standalone** (from Phase 0 `packages` section, not in monorepo):
These will be fixed in subsequent phases by modifying their repositories directly. For each, note:
- Package name, source repo URL, tier (from the artifact)
- Current version constraint
- Why it fails (PHP constraint too narrow, etc.)

**First-party monorepo splits** (from Phase 0 `packages` section, identified as monorepo splits):
These will be fixed in subsequent phases via `BrandEmbassy/services-monorepo`. For each, note:
- Package name, monorepo path, tier (from Phase 0)
- Current version constraint
- Why it fails

**Third-party** (from Phase 0 `third_party` section):
These are out of our hands — never attempt to fix them via forking or patching. For each, note:
- Package name
- Current version constraint
- Why it fails
- Whether a newer version exists that supports PHP_TARGET

Present all three lists to the user. Third-party blockers are collected here and surfaced again at the end of the entire skill for the user to resolve manually.

This phase is considered **finished** once the categorized failure lists have been presented and acknowledged by the user.
