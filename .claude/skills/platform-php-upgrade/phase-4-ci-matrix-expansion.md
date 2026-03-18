### Phase 4: CI Matrix Expansion

> Verify that platform-backend compiles and passes all quality checks on PHP_TARGET by expanding GitHub Actions CI to run on both versions.

This phase creates a single PR on `BrandEmbassy/platform-backend` that widens the PHP constraint and adds PHP_TARGET to the CI matrix for all relevant GitHub Actions workflows.

#### Step 1 — Widen `composer.json` PHP constraint

Update `require.php` in `composer.json` to include PHP_TARGET while still supporting PHP_SOURCE. For example:
- `"^8.2"` already covers `8.2` through `8.x` — likely no change needed
- `"~8.2.0"` only covers `8.2.x` — widen appropriately

The constraint **must** remain backwards-compatible with PHP_SOURCE.

#### Step 2 — Discover which workflows and jobs to expand

Scan all workflow files in `.github/workflows/`. For each workflow, determine:

1. **Is it Jenkins-agnostic?** Only modify workflows that run entirely on GitHub-hosted runners (i.e., they use `runs-on: ubuntu-*` or similar GitHub Workers). Skip workflows that delegate to Jenkins, Docker-based CI, or external infrastructure.

2. **For each job in the workflow, does the PHP version affect the outcome?** The key question is: "Would running this job on PHP_SOURCE vs PHP_TARGET potentially produce different results?"

**PHP-version-sensitive jobs (EXPAND the matrix):**
Jobs where the PHP runtime directly affects the analysis or execution result:
- **Static analysis** (e.g., PHPStan) — type checking and inference depend on the PHP version's type system
- **Unit/integration tests** (e.g., PHPUnit) — test execution depends on runtime behavior
- **Linting** — syntax validity differs across PHP versions (new/removed syntax)
- **Any job that executes PHP code** as part of its check and where behavioral differences between PHP versions could surface

**PHP-version-agnostic jobs (DO NOT expand):**
Jobs where the output is determined by the source code syntax, not the runtime:
- **Code style / formatting** (e.g., ECS, PHP-CS-Fixer) — formatting rules are syntax-level
- **Rector** — refactoring suggestions are based on AST, not runtime
- **Non-PHP jobs** (JavaScript linting, Docker builds, etc.)

#### Step 3 — Expand the CI matrix

For each identified PHP-version-sensitive job:

1. **If the job already uses a matrix strategy with a PHP version variable** (e.g., `strategy.matrix.php-version`), add PHP_TARGET to the list.

2. **If the job uses a hardcoded PHP version** (e.g., in `shivammathur/setup-php` with a fixed `php-version`), convert it to use a matrix strategy covering both PHP_SOURCE and PHP_TARGET.

3. **If the job inherits PHP version from another source** (e.g., reads from `composer.json`), assess whether it needs explicit matrix expansion or will automatically pick up the widened constraint.

Preserve any existing matrix dimensions (e.g., dependency versions, OS variants) — only add the PHP version dimension.

#### Step 4 — Create the PR

Create a single PR on `BrandEmbassy/platform-backend` containing:
- The `composer.json` constraint update (if needed)
- All workflow file modifications

Title format: `JIRA_TICKET_ID ci: add PHP PHP_TARGET to CI matrix`

#### Step 5 — Present summary and wait for user confirmation

Present the user with:

**Summary of extended CI jobs:**
For each workflow file modified, list:
- Workflow name and file path
- Which jobs were expanded
- What PHP versions they now run on

**Remind the user:**
- **All CI jobs must pass on both PHP_SOURCE and PHP_TARGET** before merging. If any job fails on PHP_TARGET, the failure must be investigated and fixed within this PR before merging.
- This is the last gate before infrastructure changes — any PHP_TARGET incompatibility caught here is far cheaper to fix than discovering it after switching the runtime.

This phase is considered **finished** once the user confirms the PR has been merged with all CI jobs green on both versions.
