# Phase 3: Determine dependency chain of all repositories

## Goal

Before lifting the PHP version constraint in first-party libraries, we need to know the correct order. This phase produces an authoritative JSON dependency tree covering all BrandEmbassy packages in bottom-up tier order.

## Step 1: Trigger the PHP Composer Upgrade Order workflow

The **PHP Composer Upgrade Order** workflow on `BrandEmbassy/github-actions` computes the bottom-up upgrade order across all repos in the BrandEmbassy GitHub organization.

```bash
gh workflow run "PHP Composer Upgrade Order" \
  --repo BrandEmbassy/github-actions
```

This runs in **tighten** mode (the default), which also produces the safe-to-bump classification used in Phase 4.

Wait for the run to complete, then download both artifacts:

```bash
# Find the latest run
gh run list --repo BrandEmbassy/github-actions \
  --workflow="PHP Composer Upgrade Order" --limit 1

# Wait for it (use the run ID from above)
gh run watch <run-id> --repo BrandEmbassy/github-actions

# Download both artifacts (upgrade-order-tighten used here, safe-to-bump used in Phase 4)
gh run download <run-id> --repo BrandEmbassy/github-actions \
  --name upgrade-order-tighten
gh run download <run-id> --repo BrandEmbassy/github-actions \
  --name safe-to-bump
```

The workflow:
1. Lists all repos in the org via GitHub API
2. Fetches `composer.json` from each
3. Builds an intra-org dependency graph
4. Computes tiers using a topological sort (Kahn's algorithm)
5. Outputs JSON grouped by tier, where tier 1 has no intra-org dependents and can be bumped first
6. Classifies packages as safe-to-bump or mixed (based on whether they only reach `platform-backend`)

**Note:** This may take a few minutes depending on the number of repositories in the org.

## Step 2: Review the output

Read `upgrade-order-tighten.json` and summarize the dependency chain for the user:
- How many packages were found
- How many tiers exist
- Which packages are in tier 1 (can be bumped immediately)
- Which packages are in the final tier (most dependencies to resolve first)
- Flag any packages whose `php_constraint` already matches or exceeds PHP_MIN (no work needed for those)
- Flag any warnings about dependency cycles

## Step 3: Confirm artifacts

Both `upgrade-order-tighten.json` and `safe-to-bump.json` are runtime artifacts from this workflow run. Do not commit them to git. The `safe-to-bump.json` will be used directly in Phase 4.

Present the summary to the user and proceed to the next phase when confirmed.
