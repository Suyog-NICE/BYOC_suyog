### Phase 5: Jenkins CI Expansion

> Expand Jenkins CI to run all platform-backend jobs (builds, tests, analysis) on PHP_TARGET as well, including the necessary Docker images and job definitions.

This phase creates two sequential PRs: first in the Docker repository (to create the images), then in infra-ci (to register the new PHP version in the Jenkins job matrix).


#### Part A — Docker Images

##### Step A1 — Discover existing image variants for PHP_SOURCE

Use GitHub MCP to list the contents of `dockerfiles/php/` in `BrandEmbassy/docker`:

```
mcp__github__get_file_contents(owner="BrandEmbassy", repo="docker", path="dockerfiles/php")
```

Identify all directories that start with `PHP_SOURCE-` (e.g., `8.2-amazon`, `8.2-debian-bullseye-ci-tests`, etc.).

These directories represent all tiers (base, ci-tests, ci-tests-xdebug) and OS flavors (amazon, debian-bullseye, debian-bookworm, etc.) currently in use. This is the **reference set** — the PHP_TARGET images must match it exactly.

##### Step A2 — Audit PHP_TARGET image variants

From the same listing, identify directories starting with `PHP_TARGET-`. For each PHP_SOURCE variant, check whether a corresponding PHP_TARGET variant:

- **Does not exist** → needs to be created (Step A3)
- **Exists but differs from the PHP_SOURCE variant** → needs to be corrected (Step A3). Read each file in both variants via GitHub MCP and compare. Any difference beyond the PHP version number itself means the image is not production-ready.

A PHP_TARGET variant is complete only if it is a faithful 1:1 mirror of the PHP_SOURCE variant (differing only in PHP version references).

##### Step A3 — Create or correct image variants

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

##### Step A4 — Create the Docker PR

Create a PR on `BrandEmbassy/docker` via GitHub MCP:

```
mcp__github__create_pull_request(owner="BrandEmbassy", repo="docker",
  title="JIRA_TICKET_ID feat: add PHP PHP_TARGET Docker images",
  head="JIRA_TICKET_ID-php-PHP_TARGET-docker-images",
  base="master",
  body="...")
```

##### Step A5 — Wait for image builds

Notify the user: the Docker PR must be merged, then images must be **built in Jenkins** and pushed to ECR. Part B depends on ECR availability.

**Do not proceed until the user confirms images are in ECR.**


#### Part B — Jenkins Job Definitions

**IMPORTANT:** infra-ci serves as an umbrella for many repositories (microservices, channel-integrations, etc.). This phase **only** modifies the platform-backend configuration. Do not touch any other repository's job definitions or shared PHP version settings.

##### Step B1 — Find the platform-backend PHP version matrix definition

In `BrandEmbassy/infra-ci`, locate the PHP version list for **platform-backend specifically**:

```
mcp__github__search_code(query="phpVersions repo:BrandEmbassy/infra-ci path:src/jobdsl/jobs")
```

As of writing, this is the `phpVersions` variable in the PlatformBackend build definition file under `src/jobdsl/jobs/`, but the path may have changed. Verify it is scoped to platform-backend and not shared across other projects.

##### Step B2 — Add PHP_TARGET to the matrix

Add PHP_TARGET to the PHP versions list. Note the comment in the source: **order of items matters** — the first entry is used as the main/default version for docker tagging and tests. Add PHP_TARGET as an **additional** entry, not as the first/primary one. The existing PHP_SOURCE should remain the primary version.

For example, if the current definition is:
```groovy
final static List<String> phpVersions = ['8.2']
```
Change it to:
```groovy
final static List<String> phpVersions = ['8.2', '8.4']
```

##### Step B3 — Create the infra-ci PR

Read the file via GitHub MCP, apply the change, push, and create the PR:

```
mcp__github__create_or_update_file(owner="BrandEmbassy", repo="infra-ci",
  path="<path-to-groovy-file>",
  content="<updated-content>",
  message="JIRA_TICKET_ID feat: add PHP PHP_TARGET to platform-backend Jenkins matrix",
  branch="JIRA_TICKET_ID-php-PHP_TARGET-jenkins-matrix")

mcp__github__create_pull_request(owner="BrandEmbassy", repo="infra-ci",
  title="JIRA_TICKET_ID feat: add PHP PHP_TARGET to platform-backend Jenkins matrix",
  head="JIRA_TICKET_ID-php-PHP_TARGET-jenkins-matrix",
  base="master",
  body="...")
```

##### Step B4 — Wait for user confirmation

After the PR is merged, notify the user:
- The **Jenkins seed job must be re-run** to generate the new build/test jobs from the updated definition. Without re-running the seed job, the new PHP version will not appear in Jenkins.

This phase is considered **finished** once the user confirms:
1. The infra-ci PR is merged
2. The Jenkins seed job has been re-run
3. The new jobs are visible in Jenkins
