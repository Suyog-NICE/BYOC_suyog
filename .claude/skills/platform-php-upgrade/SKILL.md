---
name: "Platform PHP Upgrade"
description: "Orchestrates PHP version upgrades across platform-backend and all first-party BrandEmbassy dependencies with backwards-compatible changes, infrastructure preparation, and CI validation"
when_to_use: "When upgrading PHP version across the DFO platform (e.g., 8.2 -> 8.4). Requires source and target PHP versions and a JIRA ticket ID as input."
allowed-tools: "*"
---

# Platform PHP Upgrade

Upgrade the PHP version of platform-backend and its ecosystem of first-party dependencies.

## Input

The user provides:
- **Upgrade path** in the format `<source> -> <target>`, e.g. `8.2 -> 8.4`
- **JIRA ticket ID**, e.g. `DE-12345`

Parse these into variables:
- **PHP_SOURCE**: the current PHP version (e.g. `8.2`)
- **PHP_TARGET**: the target PHP version (e.g. `8.4`)
- **JIRA_TICKET_ID**: the JIRA ticket identifier (e.g. `DE-12345`)

## General Instructions

- **Branch names** must be prefixed with JIRA_TICKET_ID, e.g. `DE-12345-php-84-compatibility`.
- **PR titles** must be prefixed with JIRA_TICKET_ID, e.g. `DE-12345 fix: PHP 8.4 compatibility`.
- **Commit messages** must reference JIRA_TICKET_ID.

**CRITICAL — Forked repositories:** Some `BrandEmbassy/*` repositories are forks of upstream open-source projects (e.g. `BrandEmbassy/Elastica` is a fork of `ruflin/Elastica`). When creating a PR in a forked repository, you **MUST** ensure the PR targets the fork, NOT the upstream repository. GitHub's default behavior (and the `gh` CLI default) is to create PRs against the upstream — this would leak proprietary code to a public repository. **Always use the `--repo` flag** with `gh pr create` (e.g. `gh pr create --repo BrandEmbassy/<repo>`) or specify `owner` explicitly with GitHub MCP tools. Verify the PR URL after creation — it must point to `github.com/BrandEmbassy/<repo>`, never to the upstream.

## No Shortcutting Policy

**Shortcutting of any kind is strictly prohibited.** Every phase must be executed completely and thoroughly, processing every repository, every package, and every step as instructed. No exceptions.

**Prohibited shortcuts include (but are not limited to):**
- **Stopping early due to transient errors.** If a tool (e.g., `gh` CLI, GitHub API) is rate-limited or returns a transient error, you must retry with backoff or wait — never proceed with partial data by saying "I'll work with what I have so far."
- **Assuming remaining items match earlier results.** If the first N repositories produce no diff, you must still process every remaining repository individually. Never conclude "the rest are probably fine too" or "I'll assume the remaining repositories are already compatible."
- **Reducing scope without user approval.** If you encounter a blocker that prevents completing a phase fully, escalate to the user. Do not silently drop items from the work list.

**Expected behavior when hitting an obstacle:** Either resolve it yourself (retry, wait, use an alternative approach) or escalate to the user with a clear description of what failed and why. Never silently reduce the scope of work.

## Execution Model

This skill runs as an **orchestrator** that stays thin: it holds the authoritative dependency lists, prompts the user for decisions, and delegates mechanical work to subagents. Each phase's internal work (API calls, file reads, diff analysis) runs inside subagent(s) to keep the orchestrator's context clean.

| Pattern | Used by |
|---------|---------|
| **1 subagent** — trigger workflow, process output, return structured result | Phases 1, 2, 4, 5, 8, 9, 10, 11, 12, 13 |
| **1 subagent + orchestrator decisions** — subagent gathers data, orchestrator prompts user for decisions, fills in results | Phase 3 |
| **N subagents in parallel** (1 per standalone repo + 1 for monorepo batch) | Phase 6 |
| **N subagents per tier** — spawn 1 subagent per repo within a tier, wait for all to finish, user confirms merge+tag, then spawn the next tier's subagents | Phase 7 |

**Orchestrator responsibilities at each phase boundary:**
1. Receive the subagent's result
2. Present it to the user
3. Get user confirmation (merge+tag, resolve blockers, etc.)
4. Pass the updated lists to the next phase's subagent(s)

## Phases

Execute each phase in order. Read the linked file for full instructions before starting the phase.

- **[Phase 1: Dependency Order Analysis](phase-1-dependency-order-analysis.md)** — Build the dependency graph and group packages into upgrade tiers (tier 1 = deepest dependencies, upgrade first).
- **[Phase 2: Dependency Working Repository Analysis](phase-2-dependency-working-repository-analysis.md)** — For each first-party package, determine which repository to edit (standalone repo or monorepo path).
- **[Phase 3: Dependency Maintenance Branch Analysis](phase-3-dependency-maintenance-branch-analysis.md)** — For each first-party package, determine which git branch to target for all subsequent work.
- **[Phase 4: Dependency Compatibility Check](phase-4-dependency-compatibility-check.md)** — Dry-run composer update to surface third-party blockers before starting the upgrade work.
- **[Phase 5: Rector Rules Analysis](phase-5-rector-rules-analysis.md)** — Fetch all rector PHP-set rules, classify each as A (BC/deprecation fix) or B (beautification), record minimum PHP version for each fix. Produces a committed cache file.
- **[Phase 6: Dependency Rector Fixes](phase-6-dependency-rector-fixes.md)** — Apply Category A rector fixes to all first-party packages. Parallelized per repository — no tier ordering needed.
- **[Phase 7: Dependency Constraint Widening & CI Expansion](phase-7-dependency-constraint-widening.md)** — Widen PHP constraints and expand CI matrices for first-party packages, tier-by-tier in dependency order.
- **[Phase 8: Platform Backend Dependency Update](phase-8-platform-backend-dependency-update.md)** — Regenerate platform-backend's `composer.lock` to pull in Phase 7 tags.
- **[Phase 9: Platform Backend Rector Fixes](phase-9-platform-backend-rector-fixes.md)** — Apply Category A rector fixes to platform-backend itself. Blocks on user confirmation and QA.
- **[Phase 10: CI Matrix Expansion](phase-10-ci-matrix-expansion.md)** — Widen platform-backend's PHP constraint and expand GitHub Actions CI to run on both versions.
- **[Phase 11: Docker Image Generation](phase-11-docker-image-generation.md)** — Create PHP_TARGET Docker images mirroring all PHP_SOURCE variants in BrandEmbassy/docker.
- **[Phase 12: Jenkins Job Expansion](phase-12-jenkins-job-expansion.md)** — Add PHP_TARGET to the platform-backend Jenkins job matrix in BrandEmbassy/infra-ci.
- **[Phase 13: Deploy Pipeline Update](phase-13-deploy-pipeline-update.md)** — Per-environment rollout of PHP_TARGET via infra-ansible, coordinated with DevOps.
