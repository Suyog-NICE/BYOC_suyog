# Phase 4: First-Party Package Upgrades

## Goal

For each first-party BrandEmbassy package that needs changes (identified in Phase 1), clone the repository, fix breaking changes, ensure backwards-compatibility with the source PHP version, update the PHP version constraint, and create a PR.

## Inputs

- `dependency-report.md` from Phase 1 (upgrade order, packages needing changes)
- `breaking-changes.md` from Phase 2 (search patterns and fixes)
- Source and target PHP versions

## Pre-Conditions

- Only process packages from the "Needs Constraint Update Only" and "Needs Investigation" categories
- Follow the upgrade order from Phase 1 (leaf packages first)
- Packages already compatible need no action

## Step 1: Clone or Prepare Repository

**CRITICAL: First check if the package is a monorepo split.** See `REFERENCE.md` → "Services-Monorepo: Read-Only Split Packages" for the complete mapping. Split packages MUST be modified through `BrandEmbassy/services-monorepo`, never directly.

### For standalone packages:

```bash
# Check if already in repos/
ls repos/<package-name> 2>/dev/null

# If not present, clone it
cd repos
gh repo clone BrandEmbassy/<package-name>
cd <package-name>
git fetch --all
git checkout -b <jira-id>-php-<target>-compat origin/master
```

### For monorepo split packages:

```bash
# Clone services-monorepo (once for all split packages)
cd repos
gh repo clone BrandEmbassy/services-monorepo
cd services-monorepo
git fetch --all
git checkout -b <jira-id>-php-<target>-compat origin/master

# Work on the package at its monorepo path:
#   libraries/<package-name>/  or  services/<package-name>/
```

**All monorepo split packages should be handled in a single PR** on `services-monorepo`. Do NOT create separate PRs on the read-only split repositories — they have no CI and changes will be overwritten by the next monorepo split.

Also check and update the **root `composer.json`** of `services-monorepo` if its PHP constraint needs changing (it has a single shared `"php"` constraint for all packages).

### CI for monorepo packages:

The monorepo has its own CI workflows (`code_analysis.yaml`, `split_tests.yaml`) that validate all packages together. Check CI status on the monorepo PR, not on the individual split repos.

### Treat services-monorepo as a first-class repository:

Beyond handling individual split packages, the monorepo itself needs to be upgraded to the target PHP version — just like any standalone repository. This means:

1. **Fix dependency resolution blockers** — run `composer install --ignore-platform-reqs` in the monorepo root and check if any transitive dependency resolves to a version that blocks the target PHP. If so, add a direct constraint in the root `composer.json` to force the compatible version.
2. **Enable the target PHP version in CI workflows** — check `split_tests.yaml` for a PHP version matrix and add the target version. Check `code_analysis.yaml` and `rector.yaml` for hardcoded PHP versions.
3. **Add matrix exclusions** — if libraries are excluded from newer PHP versions in the test matrix (to save CI time since they're tested via their consuming services), add matching exclusions for the target version.
4. **Verify the root `composer.json`** constraint covers the target PHP version (same rules as Phase 4 Step 4).

## Step 2: Run Breaking Changes Scan

Using the patterns from Phase 2's `breaking-changes.md`, scan the repository:

```bash
cd repos/<package-name>

# Run each high-risk and medium-risk pattern from breaking-changes.md
# Example:
grep -rn 'utf8_encode\|utf8_decode' --include='*.php' src/ tests/
grep -rPn '<pattern-from-phase-2>' --include='*.php' src/ tests/
```

Document all findings per repository.

## Step 3: Apply Fixes (Backwards-Compatible)

For each finding, apply the fix documented in Phase 2's breaking-changes.md.

**Cardinal rule:** Every fix MUST work on BOTH the source and target PHP versions.

**Examples of backwards-compatible fixes:**
```php
// GOOD: Works on both 8.2 and 8.4
// Before: utf8_encode($str) - removed in 8.4
// After:
mb_convert_encoding($str, 'UTF-8', 'ISO-8859-1');

// GOOD: Works on both 8.2 and 8.4
// Before: function foo(string $param = null) - deprecated implicit nullable in 8.4
// After:
function foo(?string $param = null)
```

**Examples of NON-backwards-compatible fixes (DO NOT USE):**
```php
// BAD: Only works on 8.4+
// Using new syntax/features only available in target version
```

## Step 4: Update PHP Version Constraint (Only If Needed)

Check if the existing PHP constraint in `composer.json` already allows the target version. **If it does, skip this step entirely** — don't change constraints that already work.

**Constraints that already cover 8.4 — DO NOT CHANGE:**
- `>=8.2`, `>=8.1`, `>=8.0` — covers all future versions
- `^8.2`, `^8.1`, `^8.0` — covers up to <9.0.0, includes 8.4

**Constraints that block 8.4 — MUST CHANGE:**
- `~8.2`, `~8.2.0`, `8.2.*` — only covers 8.2.x
- `>=8.2 <8.4` — explicit upper bound

When a constraint does need changing, use the dual-version format:

```json
{
  "require": {
    "php": "~8.2 || ~8.4"
  }
}
```

Also check and update (only if they reference a specific version that excludes the target):
- `composer.json` -> `config.platform.php` (if present)
- Any CI configuration files that reference PHP version (`.github/workflows/*.yml`)
- `phpstan.neon` -> `phpVersion` (if present)
- `rector.php` -> PHP version sets (if present, add target version level set)

## Step 5: Commit and Create PR

```bash
git add -A
git commit -m "<jira-id> Add PHP <target> compatibility

- Address breaking changes for PHP <target>
- Update PHP version constraint (only if it blocked target version)
- All changes are backwards-compatible with PHP <source>

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>"

git push -u origin <jira-id>-php-<target>-compat
```

Create PR following the standard PR format from CLAUDE.md. Include in the PR body:
- List of breaking changes addressed
- Confirmation of backwards-compatibility
- The PHP version constraint change

## Step 6: Track Status

Update `tasks/<jira-id>/php-upgrade/first-party-status.md`:

```markdown
# First-Party Package Upgrade Status

## Standalone Packages
| Package | Status | PR | Breaking Changes Found | Notes |
|---------|--------|----|-----------------------|-------|
| brandembassy/datetime | Constraint only | #124 | 0 | Just version bump |
| brandembassy/http | PR created | #125 | 1 (behavioral) | Needs manual review |

## Monorepo Packages (single PR on services-monorepo)
| Package | Monorepo Path | Changes | Notes |
|---------|--------------|---------|-------|
| brandembassy/utils | libraries/utils | None needed | Constraint ^8.2 covers 8.4 |
| brandembassy/redis-client | libraries/redis-client | None needed | Constraint ^8.2 covers 8.4 |

**Monorepo PR:** https://github.com/BrandEmbassy/services-monorepo/pull/XXX
```

## Parallelism

Packages at the same dependency level (e.g., all leaf packages) can be processed in parallel by separate developer agents. Packages that depend on other first-party packages should wait until their dependencies have PRs created (they don't need to be merged, just confirmed compatible).

## Important Notes

- Do NOT run CI tooling in this phase - that's Phase 7
- Do NOT attempt to install dependencies (`composer install`) - that may fail without the right PHP version
- Focus purely on code changes and constraint updates
- If a package has a `CLAUDE.md` or `.github/instructions/`, read and follow repository-specific conventions
- If a breaking change fix is ambiguous or risky, leave a `// TODO: PHP <target> - manual review needed` comment rather than guessing
- **NEVER open PRs on read-only monorepo split repos** (redis-client, rate-limiter, utils, version-conflict-solver, sqs-scheduler-client, cxone-api-client, observability, html-sanitizer, and all services/* packages). Route all changes through `BrandEmbassy/services-monorepo`

### Follow the dependency chain — NEVER work around blockers

When you encounter a package that cannot install on the target PHP version due to a transitive dependency, you MUST follow the chain and upgrade each blocking package in order. **Never** add direct constraints to force a version, override platform requirements in CI, or use any other workaround to bypass an incompatible dependency.

**Example chain:**
```
your-package requires dep-a ^3.0
  → dep-a requires dep-b ^2.4 || ^3.0
    → dep-b v3.x has php <8.4
    → dep-b v4.x supports PHP 8.4 but dep-a doesn't allow ^4.0
```

**Correct approach:**
1. Update `dep-a` to allow `dep-b ^4.0` — create a PR on dep-a's repo
2. Release/tag dep-a
3. Update your-package to use the new dep-a
4. Then enable the target PHP version in CI

**Wrong approaches (NEVER do these):**
- Adding `"dep-b": "^4.0"` to root composer.json to override resolution
- Using `--ignore-platform-reqs` in CI to skip PHP version checks
- Pinning specific versions to avoid the conflict
- Commenting out the blocking dependency

If a blocking package is third-party or otherwise cannot be upgraded automatically, **report it as a blocker** in the status tracking and move on. Do not attempt workarounds — the team will handle it manually.
