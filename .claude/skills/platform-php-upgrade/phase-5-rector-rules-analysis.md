## Phase 5: Rector Rules Analysis

> Pre-classify every rector rule from the PHP version sets so that subsequent phases can look up classifications mechanically — no per-diff reasoning needed.

**Execution**: Run this phase in **1 subagent**. It fetches rule sets from GitHub, reads existing cache, classifies new rules, writes the updated cache, and returns the classification table. The orchestrator presents the table to the user for review and commits the cache file.

This phase produces a committed cache file (`rector-rules-cache.json`) in the skill directory. Each rule gets three fields:

- **`category`**: `A` (fixes a backwards-compatibility break or deprecation — the original code would cause errors or warnings on PHP_TARGET) or `B` (beautification — adopts new syntax or features where the original code works fine on PHP_TARGET)
- **`min_php`**: the minimum PHP version the *fixed* code requires to run. For example, `RoundingModeEnumRector` produces code that uses an enum introduced in PHP 8.4, so `min_php` = `8.4` even though the rule itself belongs to the PHP 8.4 set.
- **`php_set`**: which PHP version set the rule belongs to (e.g. `8.4`, `8.3`)

Subsequent phases use this cache to decide whether to apply a rule to a given library: apply only if `category == A` **and** `min_php <= library's minimum PHP version` (from the library's `require.php` in `composer.json`).

### Step 1 — Fetch rector rule sets from GitHub

Find the latest tagged release of `rectorphp/rector`:

```bash
gh release view --repo rectorphp/rector --json tagName -q .tagName
```

Then read the PHP set configuration files from that tag. The set files live at `config/set/` and follow the pattern `php<major><minor>.php` (e.g. `php84.php`, `php83.php`, `php82.php`, etc.):

```
mcp__github__get_file_contents(owner="rectorphp", repo="rector", path="config/set", ref="<tag>")
```

Read each `php*.php` file individually. Each file returns an array of rule class names — these are all the rules in that PHP version set.

Fetch **all** PHP set files, not just those between PHP_SOURCE and PHP_TARGET. The skill's input describes platform-backend's upgrade path, but first-party libraries may support much older PHP versions (e.g. `^7.2`) and may not have had older rector rules applied. Classifying every rule ensures Phase 6 can handle any library regardless of its minimum PHP.

### Step 2 — Check existing cache

Read the rector rules cache (`rector-rules-cache.json`) from the skill directory (if it exists). The cache is keyed by rule class name — if a rule is already classified, skip it regardless of rector version. Only new rules (present in the fetched sets but absent from the cache) need classification.

### Step 3 — Classify unclassified rules

For each rule not yet in the cache:

1. Read the rule's source code from the rector repository to understand what transformation it performs
2. Determine `category`:
   - **A**: The original code would produce errors, fatal errors, deprecation warnings, or incorrect behavior on PHP_TARGET. The rule fixes this.
   - **B**: The original code works perfectly fine on PHP_TARGET. The rule just adopts newer syntax or style.
3. Determine `min_php`: What is the oldest PHP version where the *fixed* code (the output of the rule) compiles and runs correctly? For example:
   - `ExplicitNullableParamTypeRector` outputs `?Type` syntax → works since PHP 7.1 → `min_php = 7.1`
   - `RoundingModeEnumRector` outputs `RoundingMode::HalfAwayFromZero` → enum only exists in PHP 8.4 → `min_php = 8.4`
4. Write a short `reason` explaining the classification

### Step 4 — Write the cache

Write the updated cache to `rector-rules-cache.json` in the skill directory:

```json
{
  "last_fetched_from": "<tag>",
  "last_updated_at": "<ISO-8601 timestamp>",
  "rules": {
    "Rector\\Php84\\Rector\\Param\\ExplicitNullableParamTypeRector": {
      "category": "A",
      "min_php": "7.1",
      "php_set": "8.4",
      "reason": "Implicit nullable parameters deprecated in 8.4; ?Type syntax works since 7.1"
    },
    "Rector\\Php84\\Rector\\FuncCall\\RoundingModeEnumRector": {
      "category": "A",
      "min_php": "8.4",
      "php_set": "8.4",
      "reason": "Rounding mode constants deprecated in 8.4; replacement enum only exists in 8.4+"
    }
  }
}
```

Commit the cache file to the skill directory so it persists across skill runs.

### Step 5 — Present and confirm

Present the full classification table to the user, grouped by PHP set:

```
PHP 8.3 Rules:
  Rule Name                          | Cat | min_php | Reason
  -----------------------------------|-----|---------|-------
  SomeRuleRector                     |  A  |   7.4   | ...
  AnotherRuleRector                  |  B  |   8.3   | ...

PHP 8.4 Rules:
  Rule Name                          | Cat | min_php | Reason
  -----------------------------------|-----|---------|-------
  ExplicitNullableParamTypeRector    |  A  |   7.1   | ...
  RoundingModeEnumRector             |  A  |   8.4   | ...
```

Highlight any Category A rules where `min_php` > PHP_SOURCE — these rules fix real deprecations/BC breaks but produce code that won't run on PHP_SOURCE. The user should be aware that these will be skipped for libraries whose minimum PHP is below `min_php`, and that this may require manual intervention in Phase 6.

**Completion:** The user confirms the classification table is correct and the cache file is committed.
