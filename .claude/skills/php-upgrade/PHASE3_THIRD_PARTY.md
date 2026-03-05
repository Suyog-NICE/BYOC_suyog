# Phase 3: 3rd-Party Dependency Resolution

## Goal

Resolve as many 3rd-party dependency blockers as possible with straightforward fixes. Report remaining blockers for manual handling. Do NOT attempt to fork or patch composer packages.

## Inputs

- `dependency-report.md` from Phase 1 (specifically the "Potential 3rd-Party Blockers" section)
- `breaking-changes.md` from Phase 2
- Target PHP version

## Step 1: Identify All Blockers

From Phase 1's report, take the list of 3rd-party packages that may not support the target PHP version.

Additionally, if platform-backend is available locally with composer:
```bash
cd repos/platform-backend
composer why-not php <target-version> 2>&1
```

This gives the definitive list of packages blocking the upgrade.

## Step 2: Classify Each Blocker

For each blocking package, determine its status:

### Type A: Version Bump Available
The package has a newer version that supports the target PHP. Check Packagist:

```bash
# Check latest version info
gh api "https://repo.packagist.org/p2/<vendor>/<package>.json" 2>/dev/null \
  | jq '.packages["<vendor>/<package>"][:3]'
```

Or check the package's GitHub releases:
```bash
gh release list --repo <vendor>/<package> --limit 5
```

**Action:** Note the required version bump. Check if it introduces breaking API changes by reviewing the CHANGELOG/UPGRADE guide.

### Type B: Abandoned, Replacement Available
The package is abandoned and suggests a replacement.

```bash
# Check Packagist for abandonment notice
gh api "https://repo.packagist.org/p2/<vendor>/<package>.json" 2>/dev/null \
  | jq '.packages["<vendor>/<package>"][0].abandoned'
```

**Action:** Note the replacement package. This may require code changes in platform-backend.

### Type C: Dev Branch / Custom Pin
The package is pinned to a dev branch or specific commit (e.g., `predis/predis` at `v2.x-dev#<hash>`).

**Action:** Check if the dev branch now supports the target PHP version. If so, update the commit hash. If not, report as blocker.

### Type D: Truly Blocked
No newer version exists that supports the target PHP.

**Action:** Report as blocker requiring manual intervention (fork, patch, or replacement).

## Step 3: Attempt Straightforward Resolutions

For each Type A and Type B blocker:

1. **Check API compatibility:** Read the CHANGELOG between current and required version
2. **If backwards-compatible:** Note the version bump in the report
3. **If breaking changes exist:** Document what code changes would be needed in platform-backend
4. **For abandoned packages:** Document the replacement and migration effort

**Do NOT:**
- Fork any packages
- Create composer patches
- Make speculative code changes

## Step 4: Special Attention - Patched Packages

Cross-reference the blocker list with platform-backend's `extra.patches` in composer.json. Packages with patches need extra care:

```markdown
| Package | Patches | Blocker Type | Risk |
|---------|---------|-------------|------|
| predis/predis | 6 | Dev branch pin | High - patches may not apply to new version |
| slim/slim | 4 | Pinned 3.12.0 | High - patches are version-specific |
| doctrine/dbal | 1 | Version range | Medium - check if patch applies to bump |
```

For each patched package:
- Check if the patch files reference version-specific code
- Determine if the patches would apply against the newer version
- Flag any that would definitely break

## Step 5: Produce Output

Create `tasks/<jira-id>/php-upgrade/third-party-report.md`:

```markdown
# 3rd-Party Dependency Report: PHP 8.2 -> 8.4

## Resolvable (version bumps)
| Package | Current | Target | Breaking API Changes | Notes |
|---------|---------|--------|---------------------|-------|
| vendor/foo | ^2.0 | ^3.0 | None | Simple bump |
| vendor/bar | ^1.5 | ^2.0 | Method rename | Needs code changes in PB |

## Resolvable (replacements for abandoned packages)
| Package | Replacement | Migration Effort | Notes |
|---------|-------------|-----------------|-------|
| old/pkg | new/pkg | Low | Drop-in replacement |

## Blocked (needs manual intervention)
| Package | Current | Issue | Suggested Approach |
|---------|---------|-------|-------------------|
| vendor/stuck | 1.0 | No PHP 8.4 support, unmaintained | Fork or find alternative |

## Patched Packages at Risk
| Package | Patch Count | Patch Compatibility | Action Needed |
|---------|-------------|-------------------|---------------|
| predis/predis | 6 | Unknown - dev branch | Verify patches apply |
| slim/slim | 4 | Likely incompatible with bump | Re-create patches |

## Composer Changes Required
List of exact changes needed in platform-backend's composer.json:
- `"vendor/foo": "^2.0"` -> `"vendor/foo": "^3.0"`
- ...
```
