---
name: "Platform PHP Unblock Features"
description: "Drops backward-compatibility with older PHP versions after a successful platform-php-upgrade rollout, making the target version the new minimum supported version"
when_to_use: "After platform-php-upgrade is fully rolled out to all production environments and verified stable. Input is the new minimum PHP version (e.g., 8.4) and a JIRA ticket ID."
allowed-tools: "*"
---

# Platform PHP Unblock Features

After the PHP upgrade has been rolled out to all production environments and verified stable in logs, it is safe to abandon backward-compatibility with older PHP versions. This enables the codebase to start using new language features available in the minimum supported version.

## Input

The user provides:
- **New minimum PHP version**, e.g. `8.4`
- **JIRA ticket ID**, e.g. `DE-12345`

Parse into variables:
- **PHP_MIN**: the new minimum supported PHP version (e.g. `8.4`)
- **JIRA_TICKET_ID**: the JIRA ticket identifier (e.g. `DE-12345`)

## General Instructions

- **Branch names** must be prefixed with JIRA_TICKET_ID, e.g. `DE-12345-php-84-unblock-features`.
- **PR titles** must be prefixed with JIRA_TICKET_ID, e.g. `DE-12345 feat: tighten PHP constraint to >=8.4`.
- **Commit messages** must reference JIRA_TICKET_ID.

## Prerequisites

Before starting, confirm with the user:
1. All production environments of platform-backend are running on PHP_MIN (or higher)
2. No PHP-related errors observed in production logs after the rollout
3. The platform-php-upgrade skill has been fully completed

## Pre-flight check

Read `repos/platform-backend/composer.json` and check the `php` constraint in `require`.

- If the constraint already excludes versions below PHP_MIN (e.g. already `>=8.4` when PHP_MIN is `8.4`), **warn the user** that this skill may have already been run for this version. The phases will still execute but are expected to produce no code changes — each phase will simply validate that everything is already in order and skip ahead.
- If the constraint still allows older versions (e.g. `>=8.2`), proceed normally.

## Services-monorepo: read-only splits

Some `brandembassy/*` packages live inside `BrandEmbassy/services-monorepo` under `libraries/<name>` or `services/<name>`. Their individual GitHub repos (e.g. `BrandEmbassy/<name>`) are **read-only mirrors** produced by an automated split process. Changes pushed to a mirror repo will be overwritten on the next split and effectively lost.

**Rule**: Never clone, branch, or push to a read-only mirror repo. All modifications for monorepo-split packages must be made in `BrandEmbassy/services-monorepo` at the appropriate subpath.

To detect which packages are monorepo splits, fetch the directory listings:

```bash
gh api repos/BrandEmbassy/services-monorepo/contents/libraries --jq '.[].name'
gh api repos/BrandEmbassy/services-monorepo/contents/services --jq '.[].name'
```

Any `brandembassy/*` package whose name matches a directory entry is a read-only split. Cache this list at the start of Phase 4 and reuse it through Phase 5.

## Phases

Execute each phase in order. Read the linked file for full instructions before starting the phase.

- **[Phase 1: Remove stale integration tests](phase-1-remove-stale-integration-tests.md)** — Remove PR-triggered Jenkins job configurations for old PHP versions from infra-ci. Leave deploy/QA jobs and Docker images untouched. Requires seed job re-run after merge.
- **[Phase 2: Unblock platform-backend](phase-2-unblock-platform-backend.md)** — Tighten composer.json PHP constraint, update Rector sets, clean up CI matrices, and iteratively fix CI until all jobs pass.
- **[Phase 3: Determine dependency chain](phase-3-determine-dependency-chain.md)** — Trigger the `PHP Composer Upgrade Order` workflow on `BrandEmbassy/github-actions` to produce an authoritative JSON dependency tree of all BrandEmbassy packages in bottom-up tier order (also produces the safe-to-bump classification for Phase 4).
- **[Phase 4: Unblock isolated dependencies](phase-4-unblock-isolated-dependencies.md)** — Using the safe-to-bump artifact from Phase 3, identify packages solely dependent on platform-backend and apply the unblock workflow to each, with parallelism within tiers.
- **[Phase 5: Bump shared dependencies](phase-5-bump-shared-dependencies.md)** — Handle packages shared across multiple leaf implementors. Checks leaf readiness, offers major-version tagging for non-ready consumers, processes in parallel per tier.
- **[Phase 6: Update platform-backend dependencies](phase-6-update-major-versions.md)** — Update platform-backend's composer.json for any new major version tags from Phase 5. User handles lock file regeneration.

## Shared Workflows

- **[Unblock a repository](workflow-unblock-repository.md)** — Reusable workflow for tightening PHP constraint, updating Rector, cleaning CI matrices, and iteratively fixing CI in a single repository. Used by Phases 2, 4, and 5.
