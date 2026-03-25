## Phase 13: Deploy Pipeline Update

> Switch production Docker images to PHP_TARGET across all environments.

**Execution**: Run this phase in **1 subagent**. It creates the pinning PR (Step 1), then all per-environment draft PRs (Step 2), then the cleanup PR (Step 3). The orchestrator coordinates merge timing with DevOps between each environment rollout.

**Prerequisites**: Phase 12 must be complete — `phpVersions` in `infra-ci` must already include PHP_TARGET so that Docker images tagged with the new version are being built and pushed to ECR.

**IMPORTANT**: This phase produces draft PRs for `infra-ansible`. Every PR must be reviewed, merged, and deployed **in coordination with DevOps**. Do not merge any of these PRs without DevOps approval.

### What changes

Platform-backend's production Docker image is selected by the `engager_backend_php_version` Ansible variable. It controls the image tag that ECS pulls:

```yaml
# e.g. engager-backend:8-2-26.2.294
image: "{{ all_aws_ecr_repository }}/engager-backend:{{ engager_backend_php_version }}-{{ engager_backend_app_version }}"
```

This variable is defined as a role default in two files:
- `roles/be_platform_backend/defaults/main/containers.yml`
- `roles/be_platform_backend_visitors/defaults/main/main.yml`

Environments can override it in their `site.engager.yml` group_vars. Currently, most environments inherit the role default silently.

### Step 1 — Pin all environments explicitly

Before changing any version, create a **single PR** that adds `engager_backend_php_version: 'PHP_SOURCE_DASHED'` (e.g. `'8-2'`) to every environment's `site.engager.yml` that doesn't already have an explicit override. This no-op change prevents a future role default change from accidentally flipping all environments at once.

For each environment file in the rollout table below, use GitHub MCP to read it and check if `engager_backend_php_version` is already set:

```
mcp__github__get_file_contents(owner="BrandEmbassy", repo="infra-ansible",
  path="<file-path-from-table>")
```

For files that need the pin, collect all changes and push in a single commit:

```
mcp__github__push_files(owner="BrandEmbassy", repo="infra-ansible",
  branch="JIRA_TICKET_ID-pin-php-version",
  files=[{path: "<file1>", content: "<content1>"}, ...],
  message="JIRA_TICKET_ID chore: explicitly pin PHP version across all environments")

mcp__github__create_pull_request(owner="BrandEmbassy", repo="infra-ansible",
  title="JIRA_TICKET_ID chore: pin engager_backend_php_version across all environments",
  head="JIRA_TICKET_ID-pin-php-version",
  base="master",
  body="...")
```

Present this PR to the user and DevOps for review. Wait for it to be merged before proceeding.

### Step 2 — Create per-environment upgrade PRs

Create a **separate draft PR per environment** (or per rollout group if DevOps prefers), each changing `engager_backend_php_version` from the current version to the PHP_TARGET version (e.g. `'8-2'` → `'8-4'`). Use the dash-separated format that matches the Docker tag convention. For each environment, read the file via GitHub MCP, apply the version change, and create a draft PR:

```
mcp__github__get_file_contents(owner="BrandEmbassy", repo="infra-ansible", path="<file-path>")

mcp__github__create_or_update_file(owner="BrandEmbassy", repo="infra-ansible",
  path="<file-path>", content="<updated-content>",
  message="JIRA_TICKET_ID feat: upgrade PHP to PHP_TARGET in <environment>",
  branch="JIRA_TICKET_ID-php-PHP_TARGET-<environment>")

mcp__github__create_pull_request(owner="BrandEmbassy", repo="infra-ansible",
  title="JIRA_TICKET_ID feat: upgrade PHP to PHP_TARGET in <environment>",
  head="JIRA_TICKET_ID-php-PHP_TARGET-<environment>",
  base="master",
  body="...",
  draft=true)
```

Present the following rollout table to the user. The order follows the standard lower-to-production progression:

```
┌───────┬─────────────────┬──────────────────────────────────────────────────────────────────────┬────────┐
│ Order │ Environment     │ File                                                                 │ Status │
├───────┼─────────────────┼──────────────────────────────────────────────────────────────────────┼────────┤
│   1   │ NA1 DEV         │ inv/ic/na1/dev/group_vars/tag_env_dev/site.engager.yml               │        │
│   2   │ NA1 TEST        │ inv/ic/na1/test/group_vars/tag_env_test/all.yml                      │        │
│   3   │ EU1 QA          │ inv/be/eu1/group_vars/tag_env_qa/site.engager.yml                    │        │
│   4   │ NA1 STAGING     │ inv/ic/na1/staging/group_vars/tag_env_staging/site.engager.yml       │        │
│   5   │ NA1 PERF        │ inv/ic/na1/perf/group_vars/tag_env_perf/site.engager.yml             │        │
│   6   │ VF PREPRO       │ inv/be/vfes/group_vars/tag_env_prepro/site.engager.yml               │        │
├───────┼─────────────────┼──────────────────────────────────────────────────────────────────────┼────────┤
│   7   │ EU1 PROD        │ inv/be/eu1/group_vars/tag_env_prod/site.engager.yml                  │        │
│   8   │ VF PROD         │ inv/be/vfes/group_vars/tag_env_prod/site.engager.yml                 │        │
│   9   │ NA1 PROD        │ inv/ic/na1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  10   │ AU1 PROD        │ inv/ic/au1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  11   │ EU1 PROD (IC)   │ inv/ic/eu1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  12   │ UK1 PROD        │ inv/ic/uk1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  13   │ CA1 PROD        │ inv/ic/ca1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  14   │ JP1 PROD        │ inv/ic/jp1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  15   │ AE1 PROD        │ inv/ic/ae1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  16   │ JO1 PROD        │ inv/ic/jo1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  17   │ KR1 PROD        │ inv/ic/kr1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  18   │ ZA1 PROD        │ inv/ic/za1/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  19   │ NA3 PROD        │ inv/ic/na3/prod/group_vars/tag_env_prod/site.engager.yml             │        │
│  20   │ SOV AU2 PROD    │ inv/sov/au2/prod/group_vars/tag_env_prod/site.engager.yml            │        │
│  21   │ SOV EU2 PROD    │ inv/sov/eu2/prod/group_vars/tag_env_prod/site.engager.yml            │        │
│  22   │ SOV UK2 PROD    │ inv/sov/uk2/prod/group_vars/tag_env_prod/site.engager.yml            │        │
│  23   │ SOV UK3 PROD    │ inv/sov/uk3/prod/group_vars/tag_env_prod/site.engager.yml            │        │
│  24   │ FEDRAMP NA2     │ inv/fedramp/na2/moderate/group_vars/tag_env_moderate/site.engager.yml│        │
└───────┴─────────────────┴──────────────────────────────────────────────────────────────────────┴────────┘
```

**Rules for the rollout:**
- Each row = one draft PR (or DevOps may prefer grouping lower environments into one PR)
- **Merge → Deploy → Verify** before proceeding to the next row
- Every merge and deploy must be discussed and verified with DevOps separately
- After deploying to each environment, monitor logs and application health before proceeding
- Allow sufficient soak time between lower and production environments
- FedRAMP requires additional compliance approval beyond standard DevOps sign-off

### Step 3 — Update role defaults and clean up

Once **all environments** are successfully running on PHP_TARGET:

1. Update the role defaults to match:
   - `roles/be_platform_backend/defaults/main/containers.yml` → `engager_backend_php_version: 'PHP_TARGET_DASHED'`
   - `roles/be_platform_backend_visitors/defaults/main/main.yml` → `engager_backend_php_version: 'PHP_TARGET_DASHED'`
2. Remove the per-environment overrides added in Step 1 (they now match the default)
3. Remove the old PHP version from `phpVersions` in `infra-ci` if it hasn't been removed already

Read all affected files via GitHub MCP, collect the changes, and push as a single commit:

```
mcp__github__push_files(owner="BrandEmbassy", repo="infra-ansible",
  branch="JIRA_TICKET_ID-php-cleanup",
  files=[{path: "<role-defaults-1>", content: "..."}, {path: "<role-defaults-2>", content: "..."}, ...],
  message="JIRA_TICKET_ID chore: update role defaults and remove per-environment PHP overrides")

mcp__github__create_pull_request(owner="BrandEmbassy", repo="infra-ansible",
  title="JIRA_TICKET_ID chore: PHP version cleanup after PHP_TARGET rollout",
  head="JIRA_TICKET_ID-php-cleanup",
  base="master",
  body="...")
```

This cleanup PR is a no-op (all environments are already on the new version) but keeps the configuration clean.

**Completion:** The cleanup PR is merged and all environments are running on PHP_TARGET with clean configuration.
