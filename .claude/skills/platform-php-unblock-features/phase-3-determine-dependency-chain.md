# Phase 3: Determine dependency chain of all repositories

## Goal

Before lifting the PHP version constraint in first-party libraries, we need to know the correct order. This phase produces an authoritative JSON dependency tree covering all BrandEmbassy packages in bottom-up tier order.

## Step 1: Run composer-upgrade-order.py

The skill ships with a helper script that computes the bottom-up upgrade order across all repos in the BrandEmbassy GitHub organization using the `gh` CLI.

```bash
python3 skills/platform-php-unblock-features/composer-upgrade-order.py --json > skills/platform-php-unblock-features/dependency-chain.json
```

The script:
1. Lists all repos in the org via GitHub API
2. Fetches `composer.json` from each
3. Builds an intra-org dependency graph
4. Computes tiers using a topological sort (Kahn's algorithm)
5. Outputs JSON grouped by tier, where tier 1 has no intra-org dependents and can be bumped first

**Note:** This may take a few minutes depending on the number of repositories in the org.

## Step 2: Review the output

Read and summarize the dependency chain for the user:
- How many packages were found
- How many tiers exist
- Which packages are in tier 1 (can be bumped immediately)
- Which packages are in the final tier (most dependencies to resolve first)
- Flag any packages whose `php_constraint` already matches or exceeds PHP_MIN (no work needed for those)
- Flag any warnings about dependency cycles

## Step 3: Save the output

The JSON file at `skills/platform-php-unblock-features/dependency-chain.json` serves as the authoritative input for subsequent phases. Do not commit this file to git — it is a runtime artifact that may change between runs.

Present the summary to the user and proceed to the next phase when confirmed.
