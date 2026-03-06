---
name: "PHP Version Upgrade"
description: "Orchestrates PHP version upgrades across platform-backend and all first-party BrandEmbassy dependencies with backwards-compatible changes, infrastructure preparation, and CI validation"
when_to_use: "When upgrading PHP version across the DFO platform (e.g., 8.2 -> 8.4). Requires source and target PHP versions as input."
allowed-tools: "*"
---

# PHP Version Upgrade

**Multi-phase orchestration for upgrading PHP across the entire DFO platform** - from dependency analysis through infrastructure preparation to CI validation.

> **Supporting files** (read the relevant file when entering each phase):
> - `skills/php-upgrade/PHASE1_DEPENDENCY_ANALYSIS.md` - Remote dependency analysis via GitHub API
> - `skills/php-upgrade/PHASE2_BREAKING_CHANGES.md` - PHP changelog research and pattern building
> - `skills/php-upgrade/PHASE3_THIRD_PARTY.md` - 3rd-party dependency resolution
> - `skills/php-upgrade/PHASE4_FIRST_PARTY.md` - First-party BrandEmbassy package upgrades
> - `skills/php-upgrade/PHASE5_PLATFORM_BACKEND.md` - Platform backend upgrade
> - `skills/php-upgrade/PHASE6_INFRASTRUCTURE.md` - Docker images, infra-ansible, infra-ci
> - `skills/php-upgrade/PHASE7_CI_VALIDATION.md` - Spin up containers, run tests, report failures
> - `skills/php-upgrade/REFERENCE.md` - Backwards-compat rules, tooling, common pitfalls

---

## Required Inputs

Before starting, confirm with the user:

1. **Source PHP version** (e.g., `8.2`)
2. **Target PHP version** (e.g., `8.4`)
3. **JIRA ticket ID** (for branch naming and PR references)

---

## Phase Overview

```
Phase 1: Remote Dependency Analysis (GitHub API only, no cloning)
    |
    v
Phase 2: Breaking Changes Research (fetch PHP migration guides)
    |
    v
Phase 3: 3rd-Party Dependency Resolution (attempt simple fixes, report blockers)
    |
    v
Phase 4: First-Party Package Upgrades (clone only incompatible repos, fix code)
    |
    v
Phase 5: Platform Backend Upgrade (breaking changes scan, rector, phpstan)
    |
    v
Phase 6: Infrastructure Preparation (Docker, infra-ansible, infra-ci)
    |
    v
Phase 7: CI Validation & Preflight (spin up, run tests, report manual steps)
```

**Key principle:** Each phase runs in its own agent context. Do NOT load concerns from later phases into earlier ones. Each phase produces a clear output artifact that the next phase consumes.

---

## Agent Strategy

### Recommended: Agent Teams (Complex Path)

This is inherently multi-repo, multi-component work. Use agent teams from `implement-task/COMPLEX_PATH.md`.

**Team structure:**

```
Team Lead (orchestrator)
  |-- Research Agent: Phases 1-2 (dependency analysis + breaking changes)
  |-- Developer Agents (parallel where deps allow): Phase 4 (first-party packages)
  |-- Developer-PB Agent: Phase 5 (platform-backend, runs after Phase 4)
  |-- Infra Agent: Phase 6 (infrastructure, can run in parallel with Phases 4-5)
  |-- Code-Reviewer: Reviews each PR for backwards-compat correctness
  |-- Validation Agent: Phase 7 (runs last, after all PRs exist)
```

**Parallelism opportunities:**
- Phase 4 packages with no inter-dependencies can be upgraded in parallel
- Phase 6 (infrastructure) can begin as soon as Phase 2 completes (does not depend on code changes)
- Phase 7 runs strictly last

### Fallback: Sequential Mode

If agent teams are unavailable (no ACL sandbox, CI environment, etc.), run phases 1-7 sequentially as a single agent. Use compacting between phases to manage context.

---

## Phase Execution

### Before Each Phase

1. Read the corresponding phase file from `skills/php-upgrade/`
2. Confirm the phase inputs are available (from previous phase outputs)
3. Spawn the appropriate agent(s) with the phase file content as instructions

### Phase Outputs

Each phase produces a structured output:

| Phase | Output |
|-------|--------|
| 1 | `dependency-report.md` - list of all first-party packages, their PHP constraints, compatibility status |
| 2 | `breaking-changes.md` - categorized list of breaking changes with grep patterns |
| 3 | `third-party-report.md` - resolved packages, blocked packages with reasons |
| 4 | PRs for each first-party package + `first-party-status.md` |
| 5 | PR for platform-backend + `platform-backend-status.md` |
| 6 | PRs for docker/infra repos + `infrastructure-status.md` |
| 7 | `validation-report.md` - what passed, what failed, what needs manual intervention |

Store phase outputs in the task directory: `tasks/<jira-id>/php-upgrade/`

---

## Backwards Compatibility - The Cardinal Rule

**Every code change MUST be backwards-compatible with the source PHP version.**

Both the old and new Docker images will be maintained simultaneously. In case of emergency, the service will be re-released on the older PHP version. This means:

- Do NOT use syntax only available in the target version
- Do NOT remove code that only the source version needs
- Replace deprecated functions with alternatives that work on BOTH versions
- Update version constraints to allow BOTH versions explicitly (e.g., `~8.2 || ~8.4`)

See `REFERENCE.md` for detailed backwards-compat rules and examples.

---

## Scope Boundary

**This skill covers code changes, PRs, and infrastructure preparation only.** It does NOT perform actual deployments to any environment. The environment rollout plan produced by Phase 6 is a recommendation for the team to execute manually. Do not attempt to deploy, release, or modify running environments.

---

## Quick Start

```
User: "Upgrade PHP from 8.2 to 8.4, JIRA ticket DE-12345"

1. Read PHASE1_DEPENDENCY_ANALYSIS.md
2. Spawn research agent for Phases 1-2
3. Review outputs, confirm with user
4. Read PHASE3_THIRD_PARTY.md, resolve what's possible
5. Read PHASE4_FIRST_PARTY.md, spawn developer agents
6. Read PHASE5_PLATFORM_BACKEND.md, spawn PB developer
7. Read PHASE6_INFRASTRUCTURE.md, spawn infra agent (can overlap with 5-6)
8. Read PHASE7_CI_VALIDATION.md, spawn validation agent
9. Compile final report for user
```
