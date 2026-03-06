# Phase 5: Platform Backend Upgrade

## Goal

Apply all PHP breaking change fixes to the platform-backend codebase (1.1M+ LOC), update version constraints and tooling configuration, and create a PR. All changes must be backwards-compatible with the source PHP version.

## Inputs

- `breaking-changes.md` from Phase 2 (search patterns and fixes)
- `third-party-report.md` from Phase 3 (composer.json version bumps needed)
- `first-party-status.md` from Phase 4 (first-party package constraint changes)
- Source and target PHP versions

## Step 1: Prepare the Branch

```bash
cd repos/platform-backend
git fetch --all
git checkout -b <jira-id>-php-<target>-compat origin/master
```

## Step 2: Run Breaking Changes Scan

Using patterns from Phase 2, scan the entire codebase. Given the size (1.1M+ LOC), be systematic:

```bash
# For each pattern from breaking-changes.md, scan application code
grep -rn '<pattern>' --include='*.php' application/src/
grep -rn '<pattern>' --include='*.php' library/

# Also scan test code (may need fixes too)
grep -rn '<pattern>' --include='*.php' application/src/ --include='*Test.php'
grep -rn '<pattern>' --include='*.php' tests/
```

**Use Serena tools** (`find_symbol`, `search_for_pattern`, `replace_content`) for efficient code navigation in this large codebase. Prefer semantic tools over reading entire files.

**Priority order:**
1. Category A (Removed functions) - will cause fatal errors
2. Category B (Changed signatures) - will cause type errors
3. Category E (Type system) - may cause subtle bugs
4. Category D (Behavioral) - flag for manual review
5. Category C (Deprecated) - warnings only, fix for cleanliness

## Step 3: Apply Fixes

Apply fixes following the backwards-compat rules from REFERENCE.md. For platform-backend specifically:

- **Legacy code** (`library/Core/`): Be extra careful, this is older code with less test coverage
- **Application code** (`application/src/BE/`): Follow the repository's coding standards
- **Test code**: Update test assertions if they depend on changed behavior
- **Patches** (`patches/`): Check if any patches reference code affected by PHP changes

For each fix:
1. Apply the change
2. Verify it compiles mentally against both PHP versions
3. If uncertain, add `// TODO: PHP <target> - verify backwards-compat` comment

## Step 4: Update Composer Dependencies

Apply changes from Phase 3 (3rd-party bumps) and Phase 4 (first-party constraint updates):

Check if the existing PHP constraint already covers the target version:
- `>=8.2`, `^8.2` — already covers 8.4, **do not change**
- `~8.2`, `~8.2.0` — blocks 8.4, change to `~8.2 || ~8.4`

```json
{
  "require": {
    "php": "~8.2 || ~8.4",
    "brandembassy/platform-domain-types": "^51.29",
    ...
  }
}
```

**Do NOT run `composer update` yet** - that's for Phase 7 when we have the right PHP version available.

## Step 5: Update Tooling Configuration

### rector.php
Add the target PHP level set:
```php
// Add the target version's level set
$rectorConfig->sets([
    LevelSetList::UP_TO_PHP_84,  // Add this for 8.4 target
    // ... existing sets
]);
```

**Important:** Rector with the new level set may suggest additional changes. Run in dry-run mode:
```bash
# If docker container is available
docker exec be_platform-backend vendor/bin/rector process --dry-run
```

Apply only changes that are backwards-compatible. Skip any that use target-version-only syntax.

### phpstan.neon
If `phpVersion` is specified, update it:
```neon
parameters:
    phpVersion: 80400  # Update to target version for forward-looking analysis
```

**Note:** This makes phpstan check against the target version. Run phpstan and fix any new issues that arise.

### CI Configuration
Check `.github/workflows/` for PHP version references. Do NOT modify CI to run on the new version yet - that depends on infrastructure (Phase 6).

## Step 6: Verify Patches

For each package in `extra.patches`:

```bash
# Check if patch files reference changed functions/behavior
grep -l '<breaking-change-pattern>' patches/*.patch
```

If a patch references code affected by PHP changes:
1. Document it in the PR description
2. Add a TODO comment in composer.json near the patch
3. Flag for Phase 7 verification

## Step 7: Run Available Static Analysis

If the docker container is running locally:

```bash
# PHPStan
docker exec be_platform-backend composer phpstan

# ECS
docker exec be_platform-backend composer check-cs

# Unit tests (no integration - those need services)
docker exec be_platform-backend composer test
```

If docker is not available, note that static analysis should be run in Phase 7.

**Note:** PHPStan and tests will run against the CURRENT (source) PHP version in Docker. This validates backwards-compat. Testing against the target version happens in Phase 7.

## Step 8: Commit and Create PR

```bash
git add -A
git commit -m "<jira-id> Add PHP <target> compatibility to platform-backend

- Address breaking changes for PHP <target> across application code
- Update PHP version constraint (only if it blocked target version)
- Update rector.php with PHP <target> level set
- Update 3rd-party dependency versions for PHP <target> compat
- All changes are backwards-compatible with PHP <source>

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>"
```

Follow the standard PR creation workflow from CLAUDE.md, including reading and preserving the PR template.

## Step 9: Track Status

Create `tasks/<jira-id>/php-upgrade/platform-backend-status.md`:

```markdown
# Platform Backend Upgrade Status

## PR: #XXX

## Breaking Changes Addressed
| ID | Description | Files Changed | Confidence |
|----|-------------|--------------|------------|
| BC-001 | utf8_encode removal | 15 files | High |
| BC-002 | implicit nullable | 230 files | High |
| BC-005 | behavioral change X | 3 files | Medium - needs review |

## 3rd-Party Version Bumps
| Package | From | To | Notes |
|---------|------|----|----|
| vendor/foo | ^2.0 | ^3.0 | No breaking API changes |

## Patches Requiring Verification
| Package | Patch | Issue |
|---------|-------|-------|
| slim/slim | app.patch | References deprecated function |

## Static Analysis Results
- PHPStan: X errors (Y new from upgrade)
- ECS: Clean / N issues
- Unit tests: Pass / Fail (details)

## Items Flagged for Manual Review
- [ ] BC-005 behavioral change in file X
- [ ] Patch compatibility for slim/slim
```
