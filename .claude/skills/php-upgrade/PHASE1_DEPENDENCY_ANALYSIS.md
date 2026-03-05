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
| Already compatible | PHP constraint allows target version (e.g., `>=8.2` allows 8.4) | No changes needed |
| Needs constraint update only | Code is likely fine but constraint blocks (e.g., `~8.2.0`) | Update composer.json |
| Needs investigation | Constraint blocks AND may have code issues | Clone and analyze |
| Not found | Repo doesn't exist or is private | Flag for manual review |

**Important:** A constraint like `>=8.2` already allows `8.4`. Only packages with restrictive constraints like `~8.2.0`, `^8.2`, or `<8.4` need attention.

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

## Step 4: Check for Potential 3rd-Party Blockers

Run a quick check on platform-backend's 3rd-party dependencies. If `composer` is available locally:

```bash
cd repos/platform-backend
composer why-not php 8.4 2>&1 || true
```

If not available locally, inspect known problematic packages by checking their Packagist metadata:

```bash
# Check a specific package's PHP requirement on its latest version
gh api repos/<vendor>/<package>/contents/composer.json \
  --jq '.content' | base64 -d | jq -r '.require.php // "any"'
```

Focus on packages with pinned versions or `dev-*` constraints, as these are most likely to cause issues.

## Step 5: Produce Output

Create `tasks/<jira-id>/php-upgrade/dependency-report.md`:

```markdown
# PHP Upgrade Dependency Report
## Source: 8.2 -> Target: 8.4

### Already Compatible (no changes needed)
| Package | Current PHP Constraint | Notes |
|---------|----------------------|-------|
| brandembassy/utils | >=8.1 | Allows 8.4 |
| ... | ... | ... |

### Needs Constraint Update Only
| Package | Current Constraint | Required Change |
|---------|-------------------|-----------------|
| brandembassy/foo | ~8.2.0 | Change to ~8.2 || ~8.4 |

### Needs Investigation (clone in Phase 4)
| Package | Current Constraint | Reason | Dependencies |
|---------|-------------------|--------|-------------|
| brandembassy/bar | ^8.2 | Uses features deprecated in 8.4 | depends on: utils |

### Not Found / Inaccessible
| Package | Issue |
|---------|-------|
| ... | ... |

### Upgrade Order (for packages needing changes)
1. Leaf: brandembassy/x, brandembassy/y (parallel)
2. Intermediate: brandembassy/z (depends on x)
3. Root: brandembassy/w (depends on z)
4. Final: platform-backend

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
