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

- **[Phase 0: Dependency Analysis](phase-0-dependency-analysis.md)** — Build the dependency map and compute widen-order waves.
- **[Phase 1: Dependency Compatibility Check](phase-1-dependency-compatibility-check.md)** — Dry-run composer update against PHP_TARGET to find incompatible dependencies.
- **[Phase 2: Dependency Update](phase-2-dependency-update.md)** — Fix first-party packages wave-by-wave: rector analysis, backwards-compatible fixes, constraint widening, CI expansion, PRs. Waves are sequential (merge + tag before next wave).
- **[Phase 3: Platform Backend Update](phase-3-platform-backend-update.md)** — Bump composer.lock to pull Phase 2 tags, then rector-fix platform-backend itself. Two sequential PRs; blocks on user confirmation and QA.
- **[Phase 4: CI Matrix Expansion](phase-4-ci-matrix-expansion.md)** — Widen platform-backend's PHP constraint and expand GitHub Actions CI to run on both versions.
- **[Phase 5: Jenkins CI Expansion](phase-5-jenkins-ci-expansion.md)** — Two sequential PRs: (A) PHP_TARGET Docker images in BrandEmbassy/docker, (B) Jenkins job matrix in BrandEmbassy/infra-ci.
- **[Phase 6: Deploy Pipeline Update](phase-6-deploy-pipeline-update.md)** — Per-environment rollout of PHP_TARGET via infra-ansible, coordinated with DevOps.
