### Phase 0: Dependency Analysis

> Build the authoritative dependency map that all subsequent phases rely on.

This phase produces three categorized lists of platform-backend's PHP dependencies. Later phases must use these lists as their source of truth — no re-discovery needed.

**Step 1 — Trigger the PHP Dependency List workflow:**

The **PHP Dependency List** workflow on `BrandEmbassy/platform-backend` runs `composer install` and outputs a JSON list of all resolved packages (including transitive dependencies).

```bash
gh workflow run "PHP Dependency List" \
  --repo BrandEmbassy/platform-backend
```

Wait for it to complete, then retrieve the job logs:

```bash
# Find the run
gh run list --repo BrandEmbassy/platform-backend --workflow="PHP Dependency List" --limit 1

# Wait for completion
gh run watch <run-id> --repo BrandEmbassy/platform-backend

# Get the job ID
gh run view <run-id> --repo BrandEmbassy/platform-backend
# (look for the job ID in the output)

# Retrieve the full log
gh api repos/BrandEmbassy/platform-backend/actions/jobs/<job-id>/logs
```

The log contains a JSON object with an `installed` array. Each entry has:
- `name` — composer package name
- `direct-dependency` — whether it's in platform-backend's `composer.json` (true) or transitive (false)
- `source` — GitHub repository URL
- `version` — resolved version
- `description` — package description
- `abandoned` — whether the package is marked abandoned

**Step 2 — Identify monorepo read-only splits:**

Fetch the directory listings of `libraries/` and `services/` from `BrandEmbassy/services-monorepo`:

```bash
gh api repos/BrandEmbassy/services-monorepo/contents/libraries --jq '.[].name'
gh api repos/BrandEmbassy/services-monorepo/contents/services --jq '.[].name'
```

For each directory entry, the corresponding composer package name is `brandembassy/<directory-name>`. Any `brandembassy/*` dependency whose name matches one of these directories is a **read-only split** — its source lives in the monorepo and its standalone GitHub repo is a read-only mirror.

**Step 3 — Categorize all dependencies into three lists:**

Go through every entry in the `installed` array and categorize:

1. **First-party standalone** (`brandembassy/*` packages that are NOT in services-monorepo):
   These have their own repositories that we can directly modify.
   Record: package name, version, direct-dependency flag, source repo URL.

2. **First-party monorepo splits** (`brandembassy/*` packages that ARE in services-monorepo):
   These must be modified in `BrandEmbassy/services-monorepo` under `libraries/<name>` or `services/<name>`.
   Record: package name, version, direct-dependency flag, monorepo path.

3. **Third-party** (everything else):
   Record: package name, version, direct-dependency flag.

**Step 4 — Present and confirm:**

Present all three lists to the user in a clear format. These lists are the authoritative input for all subsequent phases. Confirm with the user before proceeding.
