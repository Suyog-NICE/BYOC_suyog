# Phase 5: Bump shared dependencies

## Goal

The packages not processed in Phase 4 are shared dependencies — they are used by other leaf implementors (applications/runtimes) beyond platform-backend. This phase handles those packages, either by bumping them directly or by tagging a new major version if not all consumers are ready.

## Step 1: Identify shared packages

Read the `mixed` list from `safe-to-bump.json` (produced in Phase 3, downloaded to the current working directory). Each entry includes:
- `package`: the package name
- `repo`: the repository
- `php_constraint`: current PHP constraint
- `also_used_by`: list of other leaf implementors that depend on this package

Using the cached monorepo directory listing (see SKILL.md § "Services-monorepo: read-only splits"), mark each package as **standalone** or **monorepo-split**. Monorepo-split packages must be modified in `BrandEmbassy/services-monorepo` — never in their read-only mirror repo.

## Step 2: Check leaf implementor readiness

For each unique leaf implementor from the `also_used_by` fields, check their `composer.json` PHP constraint **and confirm with the user that the leaf is actually deployed on PHP_MIN in production**.

Classify each leaf:
- **Ready**: constraint already `>=PHP_MIN` **and** user confirms the leaf is running PHP_MIN in production
- **Not ready**: constraint below PHP_MIN **or** user cannot confirm the leaf is deployed on PHP_MIN

## Step 3: Present the plan

Present a summary to the user:

| Shared package | Also used by | Leaf ready? |
|---------------|-------------|-------------|
| ... | leaf-app-1 | Ready |
| ... | leaf-app-2 | Not ready (requires >=8.2, needs >=8.4) |

For packages where **all** consuming leaves are ready: these can be processed with the standard unblock workflow.

For packages where **any** consuming leaf is not ready: present the user with two options per package (or group of packages blocked by the same leaf):

### Option A: Tag a new major version

Proceed with the unblock workflow, but immediately after merge a new major version tag must be created. This allows ready consumers to upgrade while non-ready consumers stay on the old major.

### Option B: Skip for now

The user will tighten the non-ready leaf manually and deal with the library PHP version bump only once those leaves are fully rolled out to production environments. Remove these packages from the current phase's scope.

Wait for user to decide on each group before proceeding.

## Step 4: Process ready packages

For shared packages where all consuming leaves are ready (no major version needed), process them tier by tier.

**Packages within the same tier can be processed in parallel** using sub-agents. Batch all **monorepo-split packages** from the same tier into a single PR on `services-monorepo` (see Phase 4 Step 4 for input mapping). Standalone packages each get their own PR.

For each package, execute the **[Shared Workflow: Unblock a repository](workflow-unblock-repository.md)** with the standard inputs.

**Tier ordering rule**: All PRs from tier N must be merged before starting tier N+1.

After completing each tier:
1. Report all PR URLs from that tier to the user
2. **Wait for user to confirm all desired PRs from this tier are merged**
3. Remind the user that **a new minor/patch version tag must be created** for each merged library — without a tag, Composer won't see the changes. For monorepo-split packages, remind the user that the monorepo split/release process must be triggered.
4. **Wait for user to confirm tagging is done** before starting the next tier

## Step 5: Process major-version packages

For packages where the user chose Option A (new major version), process them tier by tier. Apply the same standalone vs. monorepo-split routing as in Step 4.

**CRITICAL WARNING — present this clearly to the user before each PR in this group:**

> This is a shared library with consumers that are NOT yet on PHP_MIN.
> **IMMEDIATELY after merging this PR, a new major version tag must be created.**
> Failure to tag will break downstream consumers still on the old PHP version.

After each PR in this group:
1. Report the PR URL
2. Wait for user to confirm the PR has been merged
3. Wait for user to confirm the new major version tag has been created
4. Record the tag version (package name + tag) — this will be needed in the final phase

## Step 6: Finalize

Once all packages are processed:
1. Summarize results:
   - Packages bumped directly (no major version needed)
   - Packages bumped with new major version tag (list package + tag version)
   - Packages skipped (user chose Option B)
2. Proceed to the next phase when user confirms
