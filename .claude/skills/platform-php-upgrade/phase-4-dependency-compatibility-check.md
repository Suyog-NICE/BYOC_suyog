## Phase 4: Dependency Compatibility Check

> Surface third-party blockers and get an overview of the upgrade scope before starting the actual work.

**Execution**: Run this phase in **1 subagent**. It triggers a workflow, parses the annotations output, and returns categorized failure lists. The orchestrator presents the results and waits for the user to resolve any third-party blockers.

This phase runs a dry-run `composer update` with PHP_TARGET to find which dependencies are currently incompatible. First-party incompatibilities will be fixed in Phases 6–7, but **third-party blockers cannot be fixed by this skill** — they must be resolved by the user (wait for upstream release, find alternatives, etc.) before Phase 6 work begins.

### Step 1 — Trigger the workflow

Trigger the **PHP Upgradability Check** workflow on `BrandEmbassy/platform-backend`:

```bash
gh workflow run "PHP Upgradability Check" \
  --repo BrandEmbassy/platform-backend \
  --field php_version="<PHP_TARGET>"
```

### Step 2 — Find and watch the run

```bash
# List latest run to get the run ID
gh run list --repo BrandEmbassy/platform-backend --workflow="PHP Upgradability Check" --limit 1

# Watch until completion
gh run watch <run-id> --repo BrandEmbassy/platform-backend
```

### Step 3 — Read the results

```bash
gh run view <run-id> --repo BrandEmbassy/platform-backend
```

The ANNOTATIONS section of the output contains the composer dependency resolution errors. Each problem block lists the package, its version constraints, and why it's incompatible.

### Step 4 — Categorize failures

- **Workflow succeeded**: All dependencies are already compatible with PHP_TARGET. Phase 4 is done — proceed to Phase 5.
- **Workflow failed**: Parse the composer errors from the annotations. For each incompatible package, look it up in the first-party package list (from Phases 1–3) to categorize:

**First-party** (will be fixed in Phases 6–7):
Note for each: package name, tier, why it fails. These are informational — Phases 6–7 process all first-party packages regardless.

**Third-party** (must be resolved by the user):
These are out of our hands — never attempt to fix them via forking or patching. For each, note:
- Package name, current version constraint, why it fails
- Whether a newer version exists that supports PHP_TARGET

Present both lists to the user. **If there are third-party blockers, the user must resolve them before proceeding to Phase 5.** First-party incompatibilities are expected and will be handled in Phases 6–7.

**Completion:** The user acknowledges the results and confirms there are no unresolved third-party blockers.
