### Phase 3: Platform Backend Update

> Prepare platform-backend for PHP_TARGET compatibility without actually switching to the target version yet.

This phase applies the same rector analysis methodology as Phase 2 (see **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**), but targets `BrandEmbassy/platform-backend` itself.

#### Step 1 — Run rector and analyze output

Follow the instructions in **[shared-rector-analysis-rules.md](shared-rector-analysis-rules.md)**:
- Trigger the "PHP Upgrade Rector Proposals" workflow on `BrandEmbassy/platform-backend`
- Retrieve the rector dry-run output
- Analyze every diff using the Category A / Category B classification

Given the size of platform-backend, expect a significantly larger rector output than individual packages. Take extra care to analyze every diff — do not skip or batch-approve changes.

#### Step 2 — Prepare the PR

Create a single PR on `BrandEmbassy/platform-backend` containing only the Category A breaking-change fixes identified in Step 1. Do NOT apply Category B beautifications.

Do **not** update the `composer.json` PHP constraint in this phase — we are only preparing the code for compatibility, not declaring support for PHP_TARGET yet. That will happen in a later phase.

Title format: `fix: PHP PHP_TARGET compatibility`

#### Step 3 — Wait for user confirmation

Present the PR to the user. Stress the following:

**Before merging:**
- **All existing CI jobs must pass.** The PR is running on PHP_SOURCE (the origin version) — every quality check (PHPStan, PHPUnit, ECS, etc.) must be green. This is critical because the code will be deployed on PHP_SOURCE first and must not regress.

**After merging, before proceeding to Phase 4:**
- Suggest the user coordinates **end-to-end tests** with the QA team. The code changes are backwards-compatible and will be running on the current PHP_SOURCE infrastructure, but the scope of changes across the codebase may warrant broader validation beyond what unit tests and static analysis cover.
- Any integration tests, smoke tests, or manual QA passes that the team normally runs for significant platform-backend changes should be executed.

This phase is considered **finished** once the user confirms the PR has been merged and any additional validation is complete.
