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

For each package that needs changes:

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

## Step 4: Update PHP Version Constraint

In `composer.json`, update the PHP constraint to explicitly allow both versions:

```json
{
  "require": {
    "php": "~8.2 || ~8.4"
  }
}
```

**Important:** Use the explicit dual-version constraint `~8.2 || ~8.4` rather than `>=8.2`.

Also check and update:
- `composer.json` -> `config.platform.php` (if present)
- Any CI configuration files that reference PHP version (`.github/workflows/*.yml`)
- `phpstan.neon` -> `phpVersion` (if present)
- `rector.php` -> PHP version sets (if present, add target version level set)

## Step 5: Commit and Create PR

```bash
git add -A
git commit -m "<jira-id> Add PHP <target> compatibility

- Address breaking changes for PHP <target>
- Update PHP version constraint to ~<source> || ~<target>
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

| Package | Status | PR | Breaking Changes Found | Notes |
|---------|--------|----|-----------------------|-------|
| brandembassy/utils | PR created | #123 | 2 (utf8_encode, implicit nullable) | All fixed |
| brandembassy/datetime | Constraint only | #124 | 0 | Just version bump |
| brandembassy/http | PR created | #125 | 1 (behavioral) | Needs manual review |
```

## Parallelism

Packages at the same dependency level (e.g., all leaf packages) can be processed in parallel by separate developer agents. Packages that depend on other first-party packages should wait until their dependencies have PRs created (they don't need to be merged, just confirmed compatible).

## Important Notes

- Do NOT run CI tooling in this phase - that's Phase 7
- Do NOT attempt to install dependencies (`composer install`) - that may fail without the right PHP version
- Focus purely on code changes and constraint updates
- If a package has a `CLAUDE.md` or `.github/instructions/`, read and follow repository-specific conventions
- If a breaking change fix is ambiguous or risky, leave a `// TODO: PHP <target> - manual review needed` comment rather than guessing
