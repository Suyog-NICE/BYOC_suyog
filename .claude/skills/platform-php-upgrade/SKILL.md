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
- The `gh` CLI may be sandboxed. If commands fail with permission/TLS errors, retry with sandbox disabled.

## Phases

Execute each phase in order. Read the linked file for full instructions before starting the phase.

- **[Phase 0: Dependency Analysis](phase-0-dependency-analysis.md)** — Build the authoritative dependency map (first-party standalone, first-party monorepo splits, third-party) and compute the widen-order waves that Phase 2 relies on.
- **[Phase 1: Dependency Compatibility Check](phase-1-dependency-compatibility-check.md)** — Run a dry-run composer update against PHP_TARGET to identify which dependencies block the upgrade, categorized using Phase 0 lists.
- **[Phase 2: Dependency Update](phase-2-dependency-update.md)** — For each first-party package, run rector to identify breaking changes, apply only backwards-compatible fixes, update composer.json constraints and CI configs, and create PRs. Packages are processed in waves according to the widen-order from Phase 0. Each wave is parallelizable internally, but waves must be processed sequentially — the user must confirm all PRs from one wave are merged and tagged before the next wave begins.
- **[Phase 3: Platform Backend Update](phase-3-platform-backend-update.md)** — First, regenerate `composer.lock` via CI to pull in the newly tagged first-party dependencies from Phase 2 (separate lock-bump PR). Then run rector on platform-backend itself, apply only breaking-change fixes (no beautifications), and create a PR. Does not change the PHP constraint yet. Blocks until user confirms both PRs merged and post-merge validation (including e2e/QA) is complete.
- **[Phase 4: CI Matrix Expansion](phase-4-ci-matrix-expansion.md)** — Widen platform-backend's PHP constraint and expand GitHub Actions CI matrices to run quality checks on both PHP_SOURCE and PHP_TARGET. Blocks until user confirms PR merged with all jobs green on both versions.
- **[Phase 5: Jenkins CI Expansion](phase-5-jenkins-ci-expansion.md)** — Two sequential PRs: (A) create/audit PHP_TARGET Docker images in BrandEmbassy/docker mirroring PHP_SOURCE 1:1, then (B) add PHP_TARGET to the platform-backend Jenkins job matrix in BrandEmbassy/infra-ci. Blocks on Docker image ECR availability between parts, and on Jenkins seed job re-run after merge.
- **[Phase 6: Deploy Pipeline Update](phase-6-deploy-pipeline-update.md)** — Coordinate with DevOps to update the deploy pipeline (primarily infra-ansible) for PHP_TARGET. Manual/WIP step.
