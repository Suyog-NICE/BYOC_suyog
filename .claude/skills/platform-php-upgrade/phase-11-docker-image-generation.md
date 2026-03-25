## Phase 11: Docker Image Generation

> Create PHP_TARGET Docker images that mirror all existing PHP_SOURCE image variants.

**Execution**: Run this phase in **1 subagent**. It audits existing images, creates missing PHP_TARGET variants, and creates a PR. The orchestrator waits for the user to confirm images are built and pushed to ECR.

Platform-backend's production Docker images are version-specific — each PHP version needs its own set of base, CI, and test images. Without these, Jenkins cannot build or test with PHP_TARGET, and ECS cannot run it.

### Step 1 — Discover existing image variants for PHP_SOURCE

Use GitHub MCP to list the contents of `dockerfiles/php/` in `BrandEmbassy/docker`:

```
mcp__github__get_file_contents(owner="BrandEmbassy", repo="docker", path="dockerfiles/php")
```

Identify all directories that start with `PHP_SOURCE-` (e.g., `8.2-amazon`, `8.2-debian-bullseye-ci-tests`, etc.).

These directories represent all tiers (base, ci-tests, ci-tests-xdebug) and OS flavors (amazon, debian-bullseye, debian-bookworm, etc.) currently in use. This is the **reference set** — the PHP_TARGET images must match it exactly.

### Step 2 — Audit PHP_TARGET image variants

From the same listing, identify directories starting with `PHP_TARGET-`. For each PHP_SOURCE variant, check whether a corresponding PHP_TARGET variant:

- **Does not exist** → needs to be created (Step 3)
- **Exists but differs from the PHP_SOURCE variant** → needs to be corrected (Step 3). Read each file in both variants via GitHub MCP and compare. Any difference beyond the PHP version number itself means the image is not production-ready.

A PHP_TARGET variant is complete only if it is a faithful 1:1 mirror of the PHP_SOURCE variant (differing only in PHP version references).

### Step 3 — Create or correct image variants

For each PHP_SOURCE variant that needs a new or corrected PHP_TARGET counterpart:

1. Read all files from the PHP_SOURCE variant via GitHub MCP:
   ```
   mcp__github__get_file_contents(owner="BrandEmbassy", repo="docker",
     path="dockerfiles/php/<PHP_SOURCE>-<variant>")
   ```
   Then read each file individually.

2. For each file, create the PHP_TARGET version by replacing PHP version references (in Dockerfile `FROM` lines, .env files, etc.) to point to PHP_TARGET.

3. Collect all files across all variants and push them in a single commit:
   ```
   mcp__github__push_files(owner="BrandEmbassy", repo="docker",
     branch="JIRA_TICKET_ID-php-PHP_TARGET-docker-images",
     files=[{path: "dockerfiles/php/<PHP_TARGET>-<variant>/Dockerfile", content: "..."}, ...],
     message="JIRA_TICKET_ID feat: add PHP PHP_TARGET Docker images")
   ```

- **Do NOT change anything else.** Everything must be 1:1 with the PHP_SOURCE variant — no functionality added, removed, or modified.

**HALT condition:** If any aspect of the Docker image cannot be directly mirrored for PHP_TARGET (e.g., an extension is not available for the target version, a base image doesn't exist, a configuration syntax changed), **halt the skill immediately**. Explain thoroughly what the incompatibility is and give the user space to provide instructions on how to proceed.

### Step 4 — Create the PR

Create a PR on `BrandEmbassy/docker` via GitHub MCP:

```
mcp__github__create_pull_request(owner="BrandEmbassy", repo="docker",
  title="JIRA_TICKET_ID feat: add PHP PHP_TARGET Docker images",
  head="JIRA_TICKET_ID-php-PHP_TARGET-docker-images",
  base="master",
  body="...")
```

### Step 5 — Wait for image builds

Notify the user: the Docker PR must be merged, then images must be **built in Jenkins** and pushed to ECR. Phase 12 depends on ECR availability.

**Completion:** The user confirms Docker images are built and pushed to ECR.
