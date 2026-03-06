# Phase 7: CI Validation & Confidence Report

## Goal

Read CI results from all PRs created in previous phases and produce a comprehensive confidence report. Assess upgrade readiness per repository based on what CI actually validates (test matrix, PHPStan, ECS, etc.) and flag gaps where CI doesn't cover both the source and target PHP versions.

**This phase runs LAST**, after all code changes and infrastructure preparation are complete.

**IMPORTANT:** Do NOT attempt to spin up Docker containers, run tests locally, or execute any tooling. This phase is purely about reading CI output from existing PRs and assessing confidence.

## Inputs

- Source and target PHP versions
- All status files from previous phases (especially `SUMMARY.md` with all PR URLs)
- `breaking-changes.md` from Phase 2 (to cross-reference against CI coverage)
- `third-party-report.md` from Phase 3 (patch risk assessment)

## Step 1: Inventory All PRs and Their CI Status

For each PR created in Phases 4-6, use GitHub MCP to check:

```
mcp__github__pull_request_read (method: get_status)
```

Compile into a status table:

```markdown
| Repository | PR | CI Status | Checks Count | Details |
|-----------|-----|-----------|-------------|---------|
| ... | #NN | success/failure/pending | N | ... |
```

## Step 2: Analyze CI Configuration Per Repository

For each repository, determine what CI actually tests. Use GitHub MCP to read CI config:

```
mcp__github__get_file_contents - .github/workflows/*.yml
mcp__github__get_file_contents - Jenkinsfile (or similar)
```

Classify each repository's CI into confidence tiers based on PHP version coverage:

### Tier 1: Full Coverage (HIGHEST confidence)
- CI matrix includes BOTH source and target PHP versions
- All tooling (tests, PHPStan, ECS, etc.) passes on BOTH versions
- **Confidence: HIGHEST** - backwards compatibility fully validated, target version fully validated

### Tier 2: Target Version Only (HIGH confidence)
- CI runs on target PHP version (but not source)
- All tooling passes on target
- **Confidence: HIGH** - target version works, but backwards compat with source not CI-validated

### Tier 3: Source Version Only (MEDIUM confidence)
- CI runs on source PHP version only (target not in matrix)
- All tooling passes on source
- **Confidence: MEDIUM** - code changes don't break source, but target runtime is unvalidated

### Tier 4: Minimal CI (LOW confidence)
- Only basic checks (e.g., syntax check, composer validate)
- No test suite or static analysis on either version
- **Confidence: LOW** - constraint change is likely fine but no runtime validation

### Tier 5: No CI (MINIMAL confidence)
- No GitHub Actions, no Jenkins, no CI of any kind
- **Confidence: MINIMAL** - only the code review from earlier phases provides assurance

## Step 3: Read Failure Details

For any PR with failing CI:

1. Use Jenkins MCP to read build console output:
   ```
   mcp__jenkins__get_build_console_output
   ```

2. Or use GitHub MCP to read check run details

3. Classify each failure:
   - **Upgrade related** - caused by our changes or PHP version incompatibility
   - **Pre-existing** - fails on master too (check other recent PRs for same failure)
   - **Environment/flaky** - infrastructure issue, timeout, etc.

## Step 4: Cross-Reference with Risk Assessment

Compare CI coverage against known risks from earlier phases:

### Patch Risk Assessment
For platform-backend's composer patches:
- Which patches are covered by integration tests?
- Which patches touch code paths that CI exercises?
- Which patches are in "blind spots" (no test coverage)?

### Breaking Change Coverage
From Phase 2's breaking changes list:
- Which breaking change patterns were found and fixed? (Should be validated by CI)
- Which patterns had 0 hits but could appear at runtime? (Lower concern)
- Are there any patterns that tests wouldn't catch? (e.g., deprecation warnings only visible at runtime)

## Step 5: Produce Confidence Report

Create `tasks/<jira-id>/php-upgrade/validation-report.md`:

```markdown
# PHP Upgrade CI Validation & Confidence Report
# Source: <source-version>, Target: <target-version>

## Overall Confidence Score: [HIGHEST/HIGH/MEDIUM/LOW]

Rationale: [1-2 sentences explaining the overall assessment]

## Summary
| Confidence Tier | Description | Repositories | Count |
|----------------|------------|-------------|-------|
| HIGHEST | Both source & target in CI, all green | ... | X |
| HIGH | Target in CI, all green | ... | X |
| MEDIUM | Source in CI only, all green | ... | Y |
| LOW | Minimal CI | ... | Z |
| MINIMAL | No CI | ... | W |

## CI Results by Repository

### Tier 1: HIGHEST Confidence (both versions validated)

#### [repository-name] - PR #NNN
- **CI Status:** PASS
- **PHP versions in matrix:** <source>, <target>
- **Tooling validated:** unit tests, PHPStan, ECS (on both versions)
- **Our changes:** [constraint only / code fix / ...]
- **Confidence:** HIGHEST - fully validated on both PHP versions

### Tier 2: HIGH Confidence (target version validated)

#### [repository-name] - PR #NNN
- **CI Status:** PASS
- **PHP versions in matrix:** <target> only
- **Tooling validated:** unit tests, PHPStan, ECS
- **Our changes:** [constraint only / code fix / ...]
- **Confidence:** HIGH - target version works, source compat relies on code review

### Tier 3: MEDIUM Confidence (source version only)

#### [repository-name] - PR #NNN
- **CI Status:** PASS
- **PHP versions in matrix:** <source> only
- **Tooling validated:** unit tests, PHPStan
- **Our changes:** constraint only
- **Confidence:** MEDIUM - doesn't break source, target runtime unvalidated
- **Gap:** Add target PHP version to CI matrix for full coverage

### Tier 4: LOW Confidence

#### [repository-name] - PR #NNN
- **CI Status:** N/A or minimal
- **Our changes:** constraint only
- **Confidence:** LOW - no meaningful automated validation

### Tier 5: MINIMAL Confidence

#### [repository-name] - PR #NNN
- **CI Status:** None
- **Our changes:** constraint only
- **Confidence:** MINIMAL - relies on Phase 2 code scan only

## Failing PRs - Analysis

### [repository-name] - PR #NNN
- **Failure type:** Upgrade related / Pre-existing / Flaky
- **Error:** [key error message]
- **Root cause:** [analysis]
- **Fix needed:** [yes/no, what fix]

## Risk Areas Not Covered by CI

### Composer Patches
| Package | Patches | CI Coverage | Risk |
|---------|---------|------------|------|
| ... | N | [covered by Tier X repo / not covered] | [assessment] |

### Runtime-Only Risks
Items that no CI can catch - require actual deployment testing:
1. [risk item and why CI can't catch it]
2. [risk item and why CI can't catch it]

## Recommendations

### Before Merging
- [ ] [specific action items for failing PRs]

### Before First Deployment
- [ ] [items to verify in first environment]

### Monitoring After Deployment
- [ ] [what to watch for in logs/metrics]
```

## Important Notes

- Do NOT attempt to run any tooling locally. Read CI output only.
- Do NOT spend time trying to fix failing tests. Document failures and move on.
- The goal is an honest confidence assessment, not making everything green.
- Be explicit about what CI does and doesn't cover - the team needs to know their blind spots.
- If Jenkins MCP has connectivity issues, note the gap and try again later rather than guessing.
- Use parallel agents where possible to check multiple PRs simultaneously.
