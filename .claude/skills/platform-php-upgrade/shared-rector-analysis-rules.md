### Shared: Rector Analysis Rules

> These rules apply to any phase that uses the "PHP Upgrade Rector Proposals" workflow.

#### Triggering the workflow

```bash
gh workflow run "PHP Upgrade Rector Proposals" \
  --repo BrandEmbassy/<repo> \
  --field PHP_TARGET_VERSION="<PHP_TARGET>"
```

If the target repository does **not** have the "PHP Upgrade Rector Proposals" workflow, inform the user and **halt** — the user must add the workflow before this phase can proceed.

#### Retrieving rector output

```bash
gh run list --repo BrandEmbassy/<repo> --workflow="PHP Upgrade Rector Proposals" --limit 1
gh run watch <run-id> --repo BrandEmbassy/<repo>
gh run view --job=<job-id> --repo BrandEmbassy/<repo>
gh api repos/BrandEmbassy/<repo>/actions/jobs/<job-id>/logs
```

The rector dry-run output appears in the "Run Rector (dry-run)" step. It contains:
- Per-file diffs between `---------- begin diff ----------` and `----------- end diff -----------` markers
- `Applied rules:` listing which rector rules triggered each change
- A summary line: `N files would have been changed (dry-run) by Rector`

#### Analyzing rector output (CRITICAL)

**Every single diff in the rector output must be analyzed individually.** Each change falls into one of two categories:

**Category A — Breaking change fixes (INCLUDE in PR):**
Changes that fix code which would break or behave incorrectly on PHP_TARGET. These are changes where the code would produce errors, deprecation warnings that become errors, or incorrect behavior on the target version. Examples:
- Fixing implicit nullable parameter declarations (deprecated then removed)
- Adjusting for changed function signatures in PHP_TARGET
- Handling removed functions or constants
- Fixing incompatible return type changes in built-in classes

**Category B — Beautifications / opt-ins (EXCLUDE from PR):**
Changes that adopt new PHP_TARGET features or style improvements but where the original code works perfectly fine on PHP_TARGET. Examples:
- `StringClassNameToClassConstantRector` — converting string class names to `::class` constants
- Adding `readonly` to properties that could be readonly
- Converting to new syntax sugar (e.g., first-class callable syntax)
- Using new return types that didn't exist before but whose absence doesn't cause errors

**Decision criteria:** For each diff, ask: "Would the original code fail, produce errors, or behave incorrectly on PHP_TARGET?" If yes → Category A. If no → Category B.

**IMPORTANT — Backwards compatibility:** Every Category A change applied must also work correctly on PHP_SOURCE. The migrated code must be deployable on both PHP_SOURCE and PHP_TARGET docker images. If a breaking change fix **cannot** be made backwards-compatible (i.e., there is no code that works on both versions), **halt the entire skill** and notify the user. This is unlikely unless attempting very large version jumps.
