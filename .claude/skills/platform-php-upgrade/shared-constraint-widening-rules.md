## Shared: Constraint Widening & CI Expansion Rules

> These rules apply to any phase that widens PHP constraints and expands CI matrices (Phases 7 and 10).

### Widening `require.php` in `composer.json`

Read `composer.json` (from `target_ref` for dependencies, from `master` for platform-backend). If `require.php` doesn't already cover PHP_TARGET, widen it to cover both PHP_SOURCE and PHP_TARGET.

Examples:
- `"~8.2.0"` → `"^8.2"` (allows 8.2.x through 8.4.x)
- `">=8.2 <8.3"` → `">=8.2 <8.5"` (extends upper bound to include PHP_TARGET)
- `"^8.2"` → already covers 8.4, no change needed

The constraint **must** still support PHP_SOURCE. Never drop support for the current version.

### Expanding CI workflows

Read the workflow files from `.github/workflows/`. For each workflow, determine:

1. **Is it GitHub-hosted?** Only modify workflows that run entirely on GitHub-hosted runners (i.e., `runs-on: ubuntu-*` or similar). Skip workflows that delegate to Jenkins, Docker-based CI, or external infrastructure.

2. **For each job, does the PHP version affect the outcome?** The key question is: "Would running this job on PHP_SOURCE vs PHP_TARGET potentially produce different results?"

**PHP-version-sensitive jobs (EXPAND the matrix):**
- **Static analysis** (e.g., PHPStan) — type checking and inference depend on the PHP version
- **Unit/integration tests** (e.g., PHPUnit) — test execution depends on runtime behavior
- **Linting** — syntax validity differs across PHP versions
- **Any job that executes PHP code** where behavioral differences between versions could surface

**PHP-version-agnostic jobs (DO NOT expand):**
- **Code style / formatting** (e.g., ECS, PHP-CS-Fixer) — formatting rules are syntax-level
- **Non-PHP jobs** (JavaScript linting, Docker builds, etc.)

### How to expand the matrix

For each identified PHP-version-sensitive job:

1. **If the job already uses a matrix strategy with a PHP version variable** (e.g., `strategy.matrix.php-version`), add PHP_TARGET to the list.

2. **If the job uses a hardcoded PHP version** (e.g., in `shivammathur/setup-php` with a fixed `php-version`), convert it to use a matrix strategy covering both PHP_SOURCE and PHP_TARGET.

3. **If the job inherits PHP version from another source** (e.g., reads from `composer.json`), assess whether it needs explicit matrix expansion or will automatically pick up the widened constraint.

Preserve any existing matrix dimensions (e.g., dependency versions, OS variants) — only add the PHP version dimension.
