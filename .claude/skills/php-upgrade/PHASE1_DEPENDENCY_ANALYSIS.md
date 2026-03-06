# Phase 1: Remote Dependency Analysis

## Goal

Build a complete dependency map of all first-party BrandEmbassy packages used by platform-backend, determine their PHP version compatibility, and produce an ordered upgrade plan - **without cloning any repositories**.

## Inputs

- Source PHP version (e.g., `8.2`)
- Target PHP version (e.g., `8.4`)

## Step 1: Extract First-Party Dependencies

Read `repos/platform-backend/composer.json` (or fetch via GitHub API if not locally available).

Extract two lists:

**A) All `brandembassy/*` packages** from `require` and `require-dev` sections:
```bash
# Using gh CLI
gh api repos/BrandEmbassy/platform-backend/contents/composer.json \
  --jq '.content' | base64 -d | jq -r '
    (.require // {} | keys[]) , (.["require-dev"] // {} | keys[])
  ' | grep '^brandembassy/' | sort -u
```

**B) All custom repository sources** from `repositories` section - these indicate packages sourced from BrandEmbassy GitHub org rather than Packagist.

## Step 2: Check PHP Constraints Remotely

For each first-party package, fetch its `composer.json` from GitHub:

```bash
# For each package, derive the repo name from the package name
# brandembassy/platform-domain-types -> BrandEmbassy/platform-domain-types
PACKAGE="platform-domain-types"
gh api repos/BrandEmbassy/${PACKAGE}/contents/composer.json \
  --jq '.content' | base64 -d | jq -r '.require.php // "not specified"'
```

**Categorize each package:**

| Category | Meaning | Action |
|----------|---------|--------|
| Already compatible | PHP constraint allows target version | No changes needed |
| Needs constraint update only | Code is likely fine but constraint blocks | Update composer.json |
| Needs investigation | Constraint blocks AND may have code issues | Clone and analyze |
| Not found | Repo doesn't exist or is private | Flag for manual review |

**Constraint compatibility rules** (for target 8.4):
- `>=8.2`, `>=8.1`, `>=8.0` — **already compatible** (covers all future versions)
- `^8.2`, `^8.1`, `^8.0` — **already compatible** (`^8.2` means `>=8.2.0 <9.0.0`, includes 8.4)
- `~8.2`, `~8.2.0`, `8.2.*` — **needs update** (`~8.2` means `>=8.2.0 <8.3.0`, blocks 8.4)
- `>=8.2 <8.4` — **needs update** (explicit upper bound)

**Do NOT change constraints that already cover the target version.** The original author chose that constraint intentionally. CI is responsible for catching regressions on new PHP versions before release.

## Step 2b: Identify Monorepo Split Packages

**Before planning any changes**, determine which packages are read-only splits from `BrandEmbassy/services-monorepo`. These packages CANNOT be modified via their own repositories — changes must go through the monorepo.

Fetch the split mapping:
```bash
gh api repos/BrandEmbassy/services-monorepo/contents/.github/workflows/split_monorepo.yaml \
  --jq '.content' | base64 -d | grep -E 'local_path:|split_repository:'
```

Also check the monorepo root `composer.json` — its `"replace"` section lists all packages that are part of the monorepo.

For each first-party package from Step 1, mark whether it is:
- **Standalone** — has its own repository with CI; changes go directly to the repo
- **Monorepo split** — read-only mirror; changes go to `services-monorepo` under `libraries/<name>/` or `services/<name>/`

**In the output report, clearly annotate monorepo packages.** This determines the change strategy in Phase 4.

See `REFERENCE.md` → "Services-Monorepo: Read-Only Split Packages" for the full mapping and rules.

## Step 3: Build Dependency Graph

For packages that need changes, also fetch their `composer.json` to check if they depend on OTHER first-party packages:

```bash
gh api repos/BrandEmbassy/${PACKAGE}/contents/composer.json \
  --jq '.content' | base64 -d | jq -r '
    .require // {} | keys[] | select(startswith("brandembassy/"))
  '
```

Build a dependency order:
1. **Leaf packages** - no first-party dependencies (upgrade first)
2. **Intermediate packages** - depend only on leaf packages
3. **Root packages** - depend on intermediate packages (upgrade last, before platform-backend)

## Step 4: Check for Transitive Dependency Blockers

**A package's own PHP constraint is NOT sufficient to determine compatibility.** A package with `"php": "^8.2"` may depend on a library whose latest version doesn't support the target PHP. This makes the package **uninstallable** on the target version even though its own constraint allows it.

### For every repository that runs CI (platform-backend, services-monorepo, standalone packages with CI):

If the repo is available locally:
```bash
cd repos/<repo-name>
composer why-not php <target> 2>&1 || true
```

If not available locally, check transitive dependencies by examining each package's `require` section for non-`php`/non-`ext-*` dependencies, then recursively check those packages' PHP constraints on Packagist:

```bash
# Check a specific package's PHP requirement on its latest version
curl -s "https://repo.packagist.org/p2/<vendor>/<package>.json" | \
  jq -r '.packages["<vendor>/<package>"][0].require.php // "any"'
```

### What to look for:

1. **Direct dependencies with tight PHP constraints** — a package requiring `some-lib ^3.0` where `some-lib` v3.x has `php <target`
2. **Packages allowing multiple major versions** (e.g., `^3.0 || ^4.0`) where only the older major is installed — composer may resolve to the older version if no constraint forces the newer one
3. **Dev dependencies** (mockery-tools, phpstan, phpunit, etc.) — these must also install on the target PHP version for CI to work

### Output:

For each blocker found, document the full chain:
```
<package> requires <dep> <constraint>
  → <dep> v<X> (resolved version) has php <target-incompatible-constraint>
  → resolution: update <package> to allow <dep> <new-constraint>
```

Mark any package that has transitive blockers as **"Needs Investigation"** in the report, even if its own PHP constraint covers the target version. The investigation in Phase 4 must resolve the chain before enabling the target PHP version in CI.

## Step 5: Produce Output

Create `tasks/<jira-id>/php-upgrade/dependency-report.md`:

```markdown
# PHP Upgrade Dependency Report
## Source: 8.2 -> Target: 8.4

### Already Compatible (no changes needed)
| Package | Current PHP Constraint | Source | Notes |
|---------|----------------------|--------|-------|
| brandembassy/utils | >=8.1 | monorepo: libraries/utils | Allows 8.4 |
| brandembassy/datetime | ^8.2 | standalone | Allows 8.4 |
| ... | ... | ... | ... |

### Needs Constraint Update Only
| Package | Current Constraint | Source | Required Change |
|---------|-------------------|--------|-----------------|
| brandembassy/foo | ~8.2.0 | standalone | Change to ~8.2 || ~8.4 |

### Needs Investigation (clone in Phase 4)
| Package | Current Constraint | Source | Reason | Dependencies |
|---------|-------------------|--------|--------|-------------|
| brandembassy/bar | ~8.2 | standalone | Uses features deprecated in 8.4 | depends on: utils |

### Monorepo Split Packages
| Package | Monorepo Path | Split Repo (READ-ONLY) | Status |
|---------|--------------|------------------------|--------|
| brandembassy/redis-client | libraries/redis-client | BrandEmbassy/redis-client | Do NOT open PR on split repo |
| brandembassy/utils | libraries/utils | BrandEmbassy/utils | Do NOT open PR on split repo |
| ... | ... | ... | ... |

**All changes for monorepo packages must be made via a single PR on `BrandEmbassy/services-monorepo`.**

### Not Found / Inaccessible
| Package | Issue |
|---------|-------|
| ... | ... |

### Upgrade Order (for packages needing changes)
1. Leaf: brandembassy/x, brandembassy/y (parallel)
2. Intermediate: brandembassy/z (depends on x)
3. Root: brandembassy/w (depends on z)
4. Final: platform-backend

### Transitive Dependency Blockers
Packages whose own PHP constraint allows the target version but **cannot install** because a dependency doesn't support it:
| Package | Blocker Chain | Resolution |
|---------|--------------|------------|
| brandembassy/mockery-tools | requires nette/utils ^2.4\|\|^3.0 → v3.x has php <8.4 | Update mockery-tools to allow nette/utils ^4.0 |

### Potential 3rd-Party Blockers
| Package | Current Version | PHP Constraint | Issue |
|---------|----------------|----------------|-------|
| box/spout | 2.7.1 | ... | Pinned, may not support 8.4 |

### Patches to Verify
List all packages from composer.json `extra.patches` that may need attention:
| Package | Patch Count | Risk |
|---------|-------------|------|
| predis/predis | 6 patches | High - dev branch pin |
| slim/slim | 4 patches | Medium - pinned version |
```

## Efficiency Notes

- Use `gh api` calls in parallel where possible (batch 5-10 at a time)
- Cache responses - don't re-fetch the same composer.json twice
- If a package is on Packagist (not in custom repositories list), its PHP constraint is more likely to be permissive
- Packages in the custom `repositories` section are internal forks and need closer attention
