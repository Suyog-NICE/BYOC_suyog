# Phase 4: Unblock isolated dependencies

## Goal

Packages that are solely dependencies of platform-backend (directly or transitively down the chain reaching only platform-backend and no other leaf implementor) can have their constraints lifted immediately. This phase identifies those packages and applies the unblock workflow to each, with parallelism within tiers.

## Step 1: Load safe-to-bump classification

The `safe-to-bump.json` artifact was already downloaded in Phase 3 (it is produced by the same workflow run as `upgrade-order-tighten.json`).

Read `safe-to-bump.json`. It contains two lists:
- **safe_to_bump**: packages whose entire transitive dependent chain leads only to platform-backend — these can be bumped now
- **mixed**: packages also used by other leaf implementors — these are handled in Phase 5

## Step 2: Identify monorepo splits

Using the cached monorepo directory listing (see SKILL.md § "Services-monorepo: read-only splits"), partition the safe-to-bump packages into:

- **Standalone packages** — have their own writable repo. The shared workflow receives `REPO_PATH = repos/<repo-name>`.
- **Monorepo-split packages** — source lives in `BrandEmbassy/services-monorepo`. The shared workflow receives `REPO_PATH = repos/services-monorepo/libraries/<name>` (or `services/<name>`). All monorepo-split packages **within the same tier** are batched into a single PR on `services-monorepo`.

**Never clone or push to the standalone mirror repo of a monorepo-split package.**

## Step 3: Present the plan

Present the safe-to-bump list to the user, grouped by tier from the dependency chain. Highlight:
- Total number of packages to process
- Which are standalone vs. monorepo-split (and where their source lives)
- Which packages already have a constraint matching or exceeding PHP_MIN (no work needed)
- The tier order — lower tiers must be processed before higher tiers

Wait for user confirmation before proceeding.

## Step 4: Process packages tier by tier

Work through the safe-to-bump packages in tier order (lowest tier first). **Packages within the same tier can be processed in parallel** using sub-agents.

**For standalone packages**, execute the **[Shared Workflow: Unblock a repository](workflow-unblock-repository.md)** with:

| Input | Value |
|-------|-------|
| REPO_PATH | `repos/<repo-name>` (clone if not present) |
| REPO_NAME | The repository name |
| JIRA_TICKET_ID | Same JIRA_TICKET_ID from the skill input |
| PHP_MIN | The target minimum PHP version |

**For monorepo-split packages**, all changes go to `BrandEmbassy/services-monorepo`. Batch all monorepo-split packages from the same tier into a **single PR** on `services-monorepo`. Execute the shared workflow with:

| Input | Value |
|-------|-------|
| REPO_PATH | `repos/services-monorepo/libraries/<name>` or `repos/services-monorepo/services/<name>` |
| REPO_NAME | `services-monorepo` (note: the workflow operates on the subpath, but the branch and PR target the monorepo root) |
| JIRA_TICKET_ID | Same JIRA_TICKET_ID from the skill input |
| PHP_MIN | The target minimum PHP version |

When batching multiple monorepo-split packages into one PR, apply the shared workflow steps (rector, ECS, PHPStan) to each subpath, but commit all changes together on a single branch.

**Tier ordering rule**: All PRs from tier N must be merged before starting tier N+1, because higher-tier packages depend on lower-tier ones.

After completing each tier:
1. Report all PR URLs from that tier to the user
2. **Wait for user to confirm all desired PRs from this tier are merged**
3. Remind the user that **a new minor/patch version tag must be created** for each merged library — without a tag, Composer won't see the changes. For monorepo-split packages, remind the user that the monorepo split/release process must be triggered.
4. **Wait for user to confirm tagging is done** before starting the next tier

## Step 5: Finalize

Once all tiers are processed and the user has confirmed all desired merges:
1. Summarize the results (how many packages updated, any skipped, any issues)
2. Proceed to the next phase when user confirms
