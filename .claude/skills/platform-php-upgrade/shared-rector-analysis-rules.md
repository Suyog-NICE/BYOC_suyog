## Shared: Rector Analysis Rules

> These rules apply to any phase that uses the "PHP Upgrade Rector Proposals" workflow.

### Triggering the workflow

```bash
gh workflow run "PHP Upgrade Rector Proposals" \
  --repo BrandEmbassy/<repo> \
  --ref <target_ref> \
  --field PHP_TARGET_VERSION="<PHP_TARGET>"
```

The `--ref` parameter specifies which branch the workflow runs on. This is critical — rector must analyze the code that platform-backend actually uses, not necessarily the repo's default branch. See Phase 3 for how `target_ref` is resolved per package. Common cases:
- Default branch (master) — when the locked version's major matches the latest release
- A maintenance branch (e.g. `3.x`) — when platform-backend locks an older major version
- A named branch (e.g. `opensearch`) — when the dependency uses a `dev-<branch>` constraint

If the target repository does **not** have the "PHP Upgrade Rector Proposals" workflow **on the target ref**, inform the user and **HALT** — the user must add the workflow to that branch before this phase can proceed.

### Retrieving rector output

```bash
gh run list --repo BrandEmbassy/<repo> --workflow="PHP Upgrade Rector Proposals" --limit 1
gh run watch <run-id> --repo BrandEmbassy/<repo>
gh run download <run-id> --repo BrandEmbassy/<repo> --name rector-proposals
```

The downloaded file `rector-proposals/rector-output.txt` contains the full rector dry-run output:
- Per-file diffs between `---------- begin diff ----------` and `----------- end diff -----------` markers
- `Applied rules:` listing which rector rules triggered each change
- A summary line: `N files would have been changed (dry-run) by Rector`

### Classifying diffs using the Phase 5 rule cache (`rector-rules-cache.json`)

Load `rector-rules-cache.json` (produced in Phase 5). For each diff in the rector output:

1. Extract the `Applied rules:` list — these are fully qualified rector rule class names
2. Look up each rule in the cache to get its `category` and `min_php`
3. Determine whether to apply the diff:

| Rule category | `min_php` ≤ library's minimum PHP? | Action |
|---------------|-------------------------------------|--------|
| **A** (BC/deprecation fix) | Yes | **Apply** — include this diff in the PR |
| **A** (BC/deprecation fix) | No | **Skip** — add to skipped-A report |
| **B** (beautification) | — | **Skip** — do not include |

If a diff has multiple applied rules and some should be applied while others should be skipped, manually separate the changes: apply only the lines introduced by the applicable rules and revert the lines from the skipped rules. A skipped Category B rule might use syntax specific to a newer PHP version, which would break backwards-compatibility.

**Library's minimum PHP** is extracted from the package's `require.php` in `composer.json` (e.g. `^8.2` → `8.2`).

If a rule is not found in the cache (e.g. a new rule added since the last Phase 5 run), classify it manually using these criteria:
- **Category A**: The original code would produce errors, fatal errors, deprecation warnings, or incorrect behavior on PHP_TARGET. The rule fixes this.
- **Category B**: The original code works perfectly fine on PHP_TARGET. The rule just adopts newer syntax or style.
Flag any manually classified rules to the user.

### HALT conditions

**Skipped Category A rule that fixes a removed feature**: If a Category A rule was skipped because `min_php` > library's minimum PHP, and the rule fixes a feature that PHP_TARGET has **removed entirely** (fatal error, not just deprecation), the library will break on PHP_TARGET after constraint widening. **HALT** and notify the user — this requires manual resolution (e.g. bump the library's minimum PHP, apply an alternative fix). Skipped rules that only cause deprecation warnings on PHP_TARGET do **not** trigger a halt — report them to the user but proceed.

**Non-backwards-compatible fix**: If a Category A change cannot be made backwards-compatible with PHP_SOURCE (i.e., there is no code that works on both versions), **HALT** and notify the user.
