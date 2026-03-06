# PHP Upgrade Reference

Common rules, tooling reference, and pitfalls for the PHP upgrade process.

## Backwards Compatibility Rules

### The Cardinal Rule

**Every code change MUST work on BOTH the source and target PHP versions.**

During the transition period, both Docker images are maintained. In emergency, the service can be re-released on the older PHP version without code changes.

### Constraint Format

**Only modify constraints that actually block installation on the target PHP version.** If the existing constraint already covers the target version, leave it alone — the original author chose that constraint intentionally, and CI is responsible for catching regressions on new versions before release.

**Constraints that already cover 8.4 (DO NOT CHANGE):**
```json
"php": ">=8.2"    // covers all future versions including 8.4
"php": "^8.2"     // covers >=8.2.0 <9.0.0, includes 8.4
"php": ">=8.1"    // covers 8.4
"php": "^8.0"     // covers >=8.0.0 <9.0.0, includes 8.4
```

**Constraints that block 8.4 (MUST CHANGE):**
```json
"php": "~8.2"     // covers >=8.2.0 <8.3.0 only — change to "~8.2 || ~8.4"
"php": "~8.2.0"   // same as above
"php": "8.2.*"    // only 8.2.x — change to "~8.2 || ~8.4"
"php": ">=8.2 <8.4"  // explicit upper bound — change to ">=8.2 <8.5" or "~8.2 || ~8.4"
```

**When you do need to change a constraint**, use the dual-version format:
```json
"php": "~8.2 || ~8.4"
```

**WRONG — do not use:**
```json
"php": "~8.4"     // drops source version support, breaks backwards compat
```

### Safe Fix Patterns

```php
// Replacing removed functions - use polyfill or alternative that works on both
// GOOD:
mb_convert_encoding($str, 'UTF-8', 'ISO-8859-1'); // works on 8.2 and 8.4

// Fixing implicit nullable - explicit nullable works on both
// GOOD:
function foo(?string $param = null) // works on 8.2 and 8.4

// Fixing deprecated parameter order - new order works on both
// GOOD:
// Check the docs to confirm the new signature is accepted by both versions
```

### Unsafe Fix Patterns (DO NOT USE)

```php
// DO NOT use PHP_VERSION_ID conditionals for logic branching
if (PHP_VERSION_ID >= 80400) {
    // target-only code
} else {
    // source-only code
}
// This adds complexity and is hard to clean up later

// DO NOT use syntax only available in target version
// e.g., property hooks (8.4), asymmetric visibility (8.4)

// DO NOT remove type hints that the source version requires
```

### Edge Cases

- **Enum behavior changes:** If enum serialization/comparison changed between versions, test both
- **Type coercion strictness:** If the target version is stricter, the fix must also work on the source
- **Extension version differences:** Same extension may behave differently; use feature detection if absolutely necessary

## Services-Monorepo: Read-Only Split Packages

**CRITICAL:** Some `brandembassy/*` packages are NOT standalone repositories. They are **read-only splits** from the `BrandEmbassy/services-monorepo` monorepo. You must NEVER open PRs or push changes directly to the split repositories. All changes must go through the monorepo.

### How to Identify a Split Package

Check if the package directory exists in `services-monorepo`:
```bash
gh api repos/BrandEmbassy/services-monorepo/contents/libraries/<package-name> --jq '.type' 2>/dev/null \
  || gh api repos/BrandEmbassy/services-monorepo/contents/services/<package-name> --jq '.type' 2>/dev/null \
  || echo "not-a-split"
```

### Current Split Mapping (as of 2026-03)

**Libraries** (`libraries/` in monorepo):
| Monorepo Path | Split Repo (READ-ONLY) | Composer Package |
|---|---|---|
| `libraries/redis-client` | `BrandEmbassy/redis-client` | `brandembassy/redis-client` |
| `libraries/rate-limiter` | `BrandEmbassy/rate-limiter` | `brandembassy/rate-limiter` |
| `libraries/utils` | `BrandEmbassy/utils` | `brandembassy/utils` |
| `libraries/version-conflict-solver` | `BrandEmbassy/version-conflict-solver` | `brandembassy/version-conflict-solver` |
| `libraries/sqs-scheduler-client` | `BrandEmbassy/sqs-scheduler-client` | `brandembassy/sqs-scheduler-client` |
| `libraries/cxone-api-client` | `BrandEmbassy/cxone-api-client` | `brandembassy/cxone-api-client` |
| `libraries/observability` | `BrandEmbassy/observability` | `brandembassy/observability` |
| `libraries/html-sanitizer` | `BrandEmbassy/html-sanitizer` | `brandembassy/html-sanitizer` |

**Services** (`services/` in monorepo):
| Monorepo Path | Split Repo (READ-ONLY) |
|---|---|
| `services/migration-tool` | `BrandEmbassy/migration-tool` |
| `services/digital-oauth` | `BrandEmbassy/digital-oauth` |
| `services/digital-ihub-integration` | `BrandEmbassy/digital-ihub-integration` |
| `services/digital-forms` | `BrandEmbassy/digital-forms` |

### Rules for Monorepo Packages

1. **Never open PRs on split repos** — they are read-only mirrors pushed by the `Split Monorepo` GitHub Action
2. **Make changes in `BrandEmbassy/services-monorepo`** — clone it, create a branch, edit files under `libraries/<pkg>/` or `services/<pkg>/`, and open a PR there
3. **Check CI on the monorepo PR** — the split repos have no CI of their own; the monorepo has `code_analysis.yaml`, `split_tests.yaml`, etc.
4. **The monorepo has its own `composer.json`** at the root with a `"replace"` section for all split packages and a shared PHP constraint (`"php": "^8.2"`)
5. **PHP constraint changes for split packages** must be made in BOTH the package's own `composer.json` (under `libraries/<pkg>/composer.json` or `services/<pkg>/composer.json`) AND potentially the root `composer.json`

### Discovering the Split Mapping

If the mapping above is outdated, fetch the authoritative source:
```bash
gh api repos/BrandEmbassy/services-monorepo/contents/.github/workflows/split_monorepo.yaml \
  --jq '.content' | base64 -d
```
This workflow file contains the complete `local_path` -> `split_repository` mapping.

## Available Tools

### GitHub (Remote Analysis)

| Tool | Use For |
|------|---------|
| `gh api repos/BrandEmbassy/<repo>/contents/<path>` | Read files without cloning |
| `gh search code "<pattern>" --owner BrandEmbassy` | Cross-org code search |
| `gh repo clone BrandEmbassy/<repo>` | Clone when needed |
| `gh pr create` | Create pull requests |
| `gh release list --repo <repo>` | Check package releases |
| `mcp__github__search_code` | MCP-based code search |
| `mcp__github__get_file_contents` | MCP-based file read |
| `mcp__github__create_pull_request` | MCP-based PR creation |

### Composer (Local Analysis)

```bash
# Check what blocks the target PHP version
composer why-not php <target>

# Install without PHP version check (for static analysis)
composer install --ignore-platform-reqs

# Validate composer.json syntax
composer validate

# Check for abandoned packages
composer outdated --direct
```

### Static Analysis

```bash
# PHPStan (via docker if available)
docker exec <container> composer phpstan

# ECS
docker exec <container> composer check-cs

# Rector dry-run (shows what would change)
docker exec <container> vendor/bin/rector process --dry-run

# Unit tests
docker exec <container> composer test
```

### Serena (Semantic Code Tools)

For large codebases like platform-backend, prefer Serena over raw grep:

- `get_symbols_overview` - understand file structure
- `find_symbol` with `include_body=True` - read specific methods
- `search_for_pattern` - pattern search with context
- `replace_content` - targeted code changes
- `find_referencing_symbols` - trace dependencies

## Common Pitfalls

### 1. Forgetting Transitive Dependencies
A first-party package may depend on another first-party package. Always check the dependency graph from Phase 1 before upgrading.

### 2. Patches Breaking Silently
Composer patches may apply "successfully" but produce incorrect code if the surrounding code changed. Always verify patch application output.

### 3. Dev-Branch Packages
Packages pinned to `dev-*` branches or commit hashes (like `predis/predis`) don't follow semver. Their PHP compatibility can change without warning.

### 4. Extension Availability
Some PHP extensions may not be available for the target version immediately (e.g., `ext-relay`, `ext-imagick`). Check availability early in Phase 6.

### 5. Rector Over-Refactoring
Rector with a new PHP level set may suggest changes that use target-version-only syntax. Always review rector output and skip non-backwards-compatible suggestions.

### 6. Test Snapshots
Platform-backend uses snapshot testing (`spatie/phpunit-snapshot-assertions`). If PHP changes serialization behavior, snapshots may need updating. These updates are safe as long as the data is equivalent.

### 7. Working Around Dependency Blockers
When a transitive dependency blocks the target PHP version, NEVER add direct constraints to the root composer.json to force resolution, use `--ignore-platform-reqs` in CI, or pin specific versions. Instead, follow the dependency chain: upgrade each blocking package in order (leaf-first), and only enable the target PHP version in CI after all blockers are resolved. If a blocker is third-party or cannot be upgraded automatically, report it and let the team handle it manually.

### 8. Type Coercion in Tests
Test assertions like `assertSame(0, $result)` may fail if the target PHP version changes type coercion. Use appropriate assertion types.

## Checklist Templates

### Per-Repository Checklist
- [ ] Breaking changes scan completed
- [ ] All high-risk patterns checked
- [ ] Fixes are backwards-compatible
- [ ] PHP constraint verified (only changed if it blocked target version)
- [ ] No target-version-only syntax introduced
- [ ] PR created with clear description

### Platform Backend Additional Checklist
- [ ] `rector.php` updated with target level set
- [ ] `phpstan.neon` phpVersion updated
- [ ] All composer patches verified
- [ ] 3rd-party version bumps applied
- [ ] First-party constraint updates applied
- [ ] Legacy code (`library/`) scanned
- [ ] Test snapshots reviewed

### Infrastructure Checklist
- [ ] Target PHP Docker image exists and matches source extensions
- [ ] infra-ci pipeline supports target version
- [ ] infra-ansible roles updated
- [ ] Environment rollout plan documented
- [ ] Rollback procedure documented
