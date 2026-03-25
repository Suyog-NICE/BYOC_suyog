## Phase 12: Jenkins Job Expansion

> Add PHP_TARGET to the Jenkins job matrix for platform-backend.

**Execution**: Run this phase in **1 subagent**. It locates the platform-backend PHP version matrix in infra-ci, adds PHP_TARGET, and creates a PR. The orchestrator waits for user confirmation that the seed job has been re-run.

**Prerequisites**: Phase 11 must be complete — PHP_TARGET Docker images must already be in ECR.

Jenkins drives platform-backend's build and deploy pipeline. Adding PHP_TARGET to the job matrix ensures every build produces artifacts for both PHP versions, enabling the per-environment rollout in Phase 13.

**IMPORTANT:** infra-ci serves as an umbrella for many repositories (microservices, channel-integrations, etc.). This phase **only** modifies the platform-backend configuration. Do not touch any other repository's job definitions or shared PHP version settings.

### Step 1 — Find the platform-backend PHP version matrix definition

In `BrandEmbassy/infra-ci`, locate the PHP version list for **platform-backend specifically**:

```
mcp__github__search_code(query="phpVersions repo:BrandEmbassy/infra-ci path:src/jobdsl/jobs")
```

As of writing, this is the `phpVersions` variable in the PlatformBackend build definition file under `src/jobdsl/jobs/`, but the path may have changed. Verify it is scoped to platform-backend and not shared across other projects.

### Step 2 — Add PHP_TARGET to the matrix

Add PHP_TARGET to the PHP versions list. Note the comment in the source: **order of items matters** — the first entry is used as the main/default version for docker tagging and tests. Add PHP_TARGET as an **additional** entry, not as the first/primary one. The existing PHP_SOURCE should remain the primary version.

For example, if the current definition is:
```groovy
final static List<String> phpVersions = ['8.2']
```
Change it to:
```groovy
final static List<String> phpVersions = ['8.2', '8.4']
```

### Step 3 — Create the PR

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

(Single-file change — `create_or_update_file` is used instead of `push_files`.)

### Step 4 — Wait for user confirmation

After the PR is merged, notify the user:
- The **Jenkins seed job must be re-run** to generate the new build/test jobs from the updated definition. Without re-running the seed job, the new PHP version will not appear in Jenkins.

**Completion:**
1. The infra-ci PR is merged
2. The Jenkins seed job has been re-run
3. The new jobs are visible in Jenkins
