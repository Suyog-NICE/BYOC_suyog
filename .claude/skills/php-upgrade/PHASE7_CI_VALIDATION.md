# Phase 7: CI Validation & Preflight

## Goal

Attempt to spin up each modified repository's CI environment, run tests and static analysis against the target PHP version, and produce a comprehensive report of what passed, what failed, and what needs manual intervention.

**This phase runs LAST**, after all code changes and infrastructure preparation are complete.

## Inputs

- All status files from previous phases
- List of all repositories with PRs (from Phases 4, 5, 6)
- Target PHP version

## Approach

For each repository with changes, attempt the following in order. Stop at first failure for each repo and document the failure, then move to the next repo.

## Step 1: Inventory All Modified Repositories

Compile from previous phase outputs:

```markdown
| Repository | Phase | PR | Has Dockerfile | Has README CI instructions |
|-----------|-------|-----|---------------|---------------------------|
| brandembassy/utils | 4 | #123 | Yes/No | Yes/No |
| brandembassy/platform-domain-types | 4 | #124 | Yes/No | Yes/No |
| platform-backend | 5 | #125 | Yes | Yes |
| docker | 6 | #126 | N/A | N/A |
```

## Step 2: For Each First-Party Package

### 2a: Check for CI Setup Instructions

```bash
cd repos/<package>

# Check for common CI setup files
ls -la Dockerfile docker-compose.yml docker-compose.yaml .env.dist Makefile 2>/dev/null
cat README.md | head -100  # Look for setup instructions
ls -la .github/workflows/ 2>/dev/null  # GitHub Actions config
```

### 2b: Attempt Environment Setup

Try these in order:

1. **Docker Compose** (preferred):
   ```bash
   # Copy env file if needed
   cp .env.dist .env 2>/dev/null || true

   # Try to build/start
   docker-compose build 2>&1
   docker-compose up -d 2>&1
   ```

2. **Dockerfile** (fallback):
   ```bash
   docker build -t <package>-test . 2>&1
   ```

3. **Composer only** (minimal):
   ```bash
   # If no Docker setup, try plain composer
   composer install --ignore-platform-reqs 2>&1
   ```

### 2c: Attempt to Run Tests

If environment is up:

```bash
# Try common test commands
docker exec <container> composer test 2>&1 || \
docker exec <container> vendor/bin/phpunit 2>&1 || \
docker exec <container> make test 2>&1
```

If composer-only:
```bash
# Can only run static analysis without a full environment
vendor/bin/phpstan analyse 2>&1 || true
vendor/bin/ecs check 2>&1 || true
```

### 2d: Document Result

For each repository, record:
- Setup method attempted
- Success/failure at each step
- Error output (truncated to relevant parts)
- Whether failure is likely PHP-version-related or environment-related

## Step 3: Platform Backend Validation

Platform-backend has a known Docker setup:

```bash
cd repos/platform-backend

# Check if container is already running
docker ps | grep be_platform-backend

# If running, execute directly
docker exec be_platform-backend composer phpstan 2>&1
docker exec be_platform-backend composer check-cs 2>&1
docker exec be_platform-backend composer test 2>&1
```

**Note:** The running container uses the SOURCE PHP version. Testing against the TARGET version requires:
1. A Docker image with the target PHP version (from Phase 6)
2. Rebuilding the container with the new image

If the target PHP image is available:
```bash
# This depends on the Docker setup - document what's needed
# rather than blindly attempting
```

## Step 4: Verify Composer Patches

For platform-backend, verify all patches still apply:

```bash
cd repos/platform-backend

# Remove vendor and reinstall to test patch application
# (Only if target PHP container is available)
docker exec <target-php-container> composer install 2>&1
```

Check output for:
- `Applying patch` messages (success)
- `Could not apply patch` messages (failure)
- Any deprecation warnings from patched code

## Step 5: Produce Validation Report

Create `tasks/<jira-id>/php-upgrade/validation-report.md`:

```markdown
# CI Validation Report: PHP <source> -> <target>

## Summary
- Repositories tested: X
- Fully passing: Y
- Partially passing: Z
- Failed / Not testable: W

## Results by Repository

### brandembassy/utils
- **Setup:** Docker Compose - SUCCESS
- **Tests:** 45/45 passing
- **PHPStan:** Clean
- **Status:** PASS

### brandembassy/platform-domain-types
- **Setup:** Docker Compose - SUCCESS
- **Tests:** 120/122 passing (2 failures)
- **Failures:**
  - `SomeTest::testFoo` - Type error on line 42 (PHP <target> stricter type coercion)
  - `SomeTest::testBar` - Deprecated function warning treated as error
- **Status:** NEEDS ATTENTION

### brandembassy/http
- **Setup:** Failed - no Dockerfile, no docker-compose.yml
- **Composer install:** Success with --ignore-platform-reqs
- **PHPStan:** Clean
- **Tests:** Could not run (requires Redis)
- **Status:** PARTIALLY VALIDATED

### platform-backend
- **Setup:** Docker container running (source PHP version)
- **PHPStan:** X errors (Y new)
- **ECS:** Clean
- **Unit tests:** X/Y passing
- **Target PHP version test:** NOT POSSIBLE (no target image available yet)
- **Patches:** All applying / X failing
- **Status:** NEEDS TARGET PHP VALIDATION

## Manual Intervention Required

### Blocking Issues
Items that MUST be resolved before deployment:

1. **[package]** - [specific failure and suggested fix]
2. **[package]** - [specific failure and suggested fix]

### Non-Blocking Issues
Items that should be fixed but don't block the upgrade:

1. **[package]** - Deprecation warnings (code works but noisy)
2. **[package]** - Test environment could not be set up

### Not Validated
Repositories that could not be tested at all:

1. **[package]** - Reason: no Docker setup, requires manual testing
2. **[package]** - Reason: private dependencies not available

## Recommendations
- [ ] Fix blocking issues in listed repositories
- [ ] Build target PHP Docker image (if not available)
- [ ] Run full integration test suite on DEV environment after deployment
- [ ] Monitor error logs for first 24h after each environment deployment
```

## Important Notes

- Do NOT spend excessive time debugging CI setup issues. If it doesn't work after 2-3 attempts, document the failure and move on.
- The goal is a REPORT, not fixing everything. Fixes belong in earlier phases.
- If you discover new breaking changes during validation that weren't caught in Phase 2, document them prominently for iteration.
- Keep detailed error output in the report - humans will need it for manual fixes.
- Distinguish between "fails because of PHP version change" and "fails because of environment setup" - only the former matters.
