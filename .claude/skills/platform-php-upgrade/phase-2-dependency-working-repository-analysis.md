## Phase 2: Dependency Working Repository Analysis

> Identify which repository to edit for each first-party dependency, accounting for monorepo read-only splits.

**Execution**: Run this phase in **1 subagent**. It makes 2 API calls to list monorepo directories, cross-references with the Phase 1 dependency artifact (`organized-dependencies.json`), and returns the enriched list. The orchestrator presents the categorized list to the user for confirmation.

Some `brandembassy/*` packages have their own GitHub repository, while others live inside `BrandEmbassy/services-monorepo` and are automatically mirrored to standalone repos as **read-only splits**. You cannot push changes to a read-only split — you must edit the monorepo instead.

This phase adds two fields to each first-party package from Phase 1: `type` (standalone or monorepo-split) and `working_repository` (where to actually make code changes).

### Step 1 — Identify monorepo read-only splits

Fetch the directory listings of `libraries/` and `services/` from `BrandEmbassy/services-monorepo`:

```bash
gh api repos/BrandEmbassy/services-monorepo/contents/libraries --jq '.[].name'
gh api repos/BrandEmbassy/services-monorepo/contents/services --jq '.[].name'
```

The composer package name for each directory is `brandembassy/<directory-name>`. Any `brandembassy/*` dependency matching one of these directories is a **read-only split** — its source lives in the monorepo; the standalone repo is a read-only mirror.

### Step 2 — Add type and working repository to each package

Cross-reference the `packages` map from the Phase 1 artifact with the monorepo split list. For each first-party package, add two fields:

- **`type`**: `standalone` or `monorepo-split`
- **`working_repository`**:
  - For standalone packages: the source repo URL (already in the artifact)
  - For monorepo-split packages: `BrandEmbassy/services-monorepo` under `libraries/<name>` or `services/<name>`

This produces two authoritative lists for all subsequent phases:

1. **First-party** — package name, version, tier, direct-dependency flag, type, working repository
2. **Third-party** — package name, version, direct-dependency flag (unchanged from Phase 1)

### Step 3 — Present and confirm

Present the enriched first-party list to the user, clearly showing the `type` and `working_repository` columns. Highlight monorepo-split packages since they require a different PR workflow (all monorepo-split changes within a tier are batched into a single monorepo PR).

**Completion:** The user confirms the categorized lists are correct.
