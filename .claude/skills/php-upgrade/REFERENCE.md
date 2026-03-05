# PHP Upgrade Reference

Common rules, tooling reference, and pitfalls for the PHP upgrade process.

## Backwards Compatibility Rules

### The Cardinal Rule

**Every code change MUST work on BOTH the source and target PHP versions.**

During the transition period, both Docker images are maintained. In emergency, the service can be re-released on the older PHP version without code changes.

### Constraint Format

Use explicit dual-version constraints:

```json
// CORRECT
"php": "~8.2 || ~8.4"

// WRONG - too broad, allows untested versions like 8.3
"php": ">=8.2"

// WRONG - only allows target
"php": "~8.4"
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

### 7. Type Coercion in Tests
Test assertions like `assertSame(0, $result)` may fail if the target PHP version changes type coercion. Use appropriate assertion types.

## Checklist Templates

### Per-Repository Checklist
- [ ] Breaking changes scan completed
- [ ] All high-risk patterns checked
- [ ] Fixes are backwards-compatible
- [ ] PHP constraint updated to `~<source> || ~<target>`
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
