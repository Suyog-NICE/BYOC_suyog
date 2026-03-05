# Phase 2: Breaking Changes Research

## Goal

Fetch the official PHP migration guides for every minor version between source and target, categorize all breaking changes, and build grep-able search patterns for automated codebase scanning.

## Inputs

- Source PHP version (e.g., `8.2`)
- Target PHP version (e.g., `8.4`)

## Step 1: Fetch Migration Guides

For each minor version between source and target, fetch the official PHP migration guide:

```bash
# PHP migration guides follow this URL pattern:
# https://www.php.net/manual/en/migration83.php (for 8.2 -> 8.3)
# https://www.php.net/manual/en/migration84.php (for 8.3 -> 8.4)
```

Use `WebFetch` to retrieve:
- `migrationXY.incompatible.php` - Backward Incompatible Changes
- `migrationXY.deprecated.php` - Deprecated Features
- `migrationXY.new-features.php` - New Features (for awareness, not action)
- `migrationXY.changed-functions.php` - Changed Functions
- `migrationXY.other-changes.php` - Other Changes

For an 8.2 -> 8.4 upgrade, fetch guides for BOTH 8.3 and 8.4.

## Step 2: Categorize Breaking Changes

Organize every breaking change into categories:

### Category A: Removed Functions/Classes
Functions, classes, or constants that were removed entirely.

### Category B: Changed Function Signatures
Parameters added, removed, or types changed.

### Category C: Deprecated Features
Features deprecated in target version (will work but emit warnings).

### Category D: Behavioral Changes
Same function, different behavior (most dangerous - hardest to grep for).

### Category E: Type System Changes
Stricter type checking, changed type coercion rules.

### Category F: Extension Changes
Changes to PHP extensions (relevant extensions from platform-backend: apcu, bcmath, curl, gd, gmp, intl, mbstring, openssl, pcntl, pdo_mysql, relay, tokenizer, xml, zip, imagick).

## Step 3: Build Search Patterns

For each breaking change, create a grep pattern:

```markdown
### BC-001: `utf8_encode()` and `utf8_decode()` removed in 8.4
- **Category:** A (Removed)
- **Risk:** High
- **Pattern:** `grep -rn 'utf8_encode\|utf8_decode' --include='*.php'`
- **Fix:** Replace with `mb_convert_encoding($string, 'UTF-8', 'ISO-8859-1')` (works on both 8.2 and 8.4)
- **Backwards-compatible:** Yes

### BC-002: Implicit nullable parameter types deprecated in 8.4
- **Category:** C (Deprecated)
- **Risk:** Medium
- **Pattern:** `grep -rPn 'function\s+\w+\([^)]*(?:string|int|float|bool|array|object)\s+\$\w+\s*=\s*null' --include='*.php'`
- **Fix:** Add explicit `?` to type (e.g., `?string $param = null`) - works on both versions
- **Backwards-compatible:** Yes
```

**Important for pattern building:**
- Patterns MUST be POSIX-compatible (work with both `grep` and `Grep` tool)
- Include both the function name AND common usage patterns
- Note whether the fix is backwards-compatible with the source version
- For behavioral changes where grep is insufficient, note "Manual review required"

## Step 4: Produce Output

Create `tasks/<jira-id>/php-upgrade/breaking-changes.md`:

```markdown
# PHP Breaking Changes: 8.2 -> 8.4

## Summary
- Total breaking changes: N
- Category A (Removed): X
- Category B (Signatures): X
- Category C (Deprecated): X
- Category D (Behavioral): X
- Category E (Types): X
- Category F (Extensions): X

## High-Risk Changes (scan all repos)
[Changes that are commonly used in PHP codebases]

### BC-001: ...
- Category: ...
- Pattern: ...
- Fix: ...
- Backwards-compatible: Yes/No

## Medium-Risk Changes (scan platform-backend)
[Changes less likely to affect typical codebases]

## Low-Risk Changes (awareness only)
[Changes unlikely to affect our codebase but worth documenting]

## Patterns Not Grep-able (manual review required)
[Behavioral changes that require code understanding]
```

## Notes

- Always verify fix suggestions against BOTH PHP versions
- When in doubt about backwards-compat of a fix, mark it as "needs manual review"
- Include links to the official PHP documentation for each change
- For deprecations: the code will still WORK, but emit E_DEPRECATED warnings. Fix them to be clean, but they're not blockers.
