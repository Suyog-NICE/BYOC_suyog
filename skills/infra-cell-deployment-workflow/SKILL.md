---
name: "Complete Cell Creation and Deployment Workflow"
description: "End-to-end guide for creating, configuring, and deploying a new cell in the infrastructure"
when_to_use: "When you need to create and deploy a new cell to an environment. This is the PRIMARY skill for cell deployment, covering infra-terraform resource generation, infra-ansible configuration, infra-ci job setup, and the complete two-phase deployment process."
allowed-tools: "Bash(make:*), Bash(python:*), Bash(git:*), Bash(find:*), AskUserQuestion, Read, Edit, Write"
---

# Complete Cell Creation and Deployment Workflow

## ⚠️ This is the PRIMARY skill for cell deployment
Use this skill whenever you need to create or deploy a new cell. This comprehensive workflow covers:
- ✅ Terraform resource generation (infra-terraform)
- ✅ Ansible configuration (infra-ansible)
- ✅ CI job setup (infra-ci)
- ✅ Two-phase deployment process
- ✅ Monitoring and verification

**Note**: The `infra-terraform-add-cell` skill is superseded by this workflow (see Related Skills section).

## Purpose
This skill provides comprehensive guidance for creating and deploying a new cell in the Digital Platform infrastructure. It covers the complete end-to-end workflow across multiple repositories (infra-terraform, infra-ansible, and infra-ci) and includes the two-phase deployment process required for cell initialization.

## What is a Cell?
A cell is a complete set of infrastructure resources that provides an isolated compute and data layer for the platform. Each cell includes:
- **ECS Cluster** - Container orchestration for running services
- **Load Balancers** - ALB and NLB for traffic distribution
- **ElastiCache Clusters** - Redis caching for platform, eventhub, visitors, and tracked data
- **API Gateways** - Entry points for EventHub API traffic
- **CloudFront Distributions** - CDN for EventHub content delivery
- **Kinesis Streams** - Data streaming infrastructure

Cells enable horizontal scaling by allowing the platform to distribute load across multiple isolated resource sets.

## Prerequisites

### Required Information
1. **Cell ID**: 3-digit numeric string (e.g., `001`, `002`, `003`)
2. **Target Environment**: Full path to environment (e.g., `env/ic/na1/prod`)
3. **Resource Sizing**: Decisions on instance types and shard counts (or use defaults)

### Required Access
- Write access to `infra-terraform` repository
- Write access to `infra-ci` repository
- Write access to `infra-ansible` repository
- Python 3 with venv support
- Copier installed (`pip install copier`)
- Git configured with appropriate credentials

### Working Directory Requirements
- Must be in `infra-terraform` repository root for cell creation
- Must be in `infra-ci` repository root for CI job configuration
- Must be in `infra-ansible` repository root for cell configuration

## Complete Workflow Overview

```
Phase 1: Infrastructure Template Creation (infra-terraform)
├── 1. Prepare Python environment
├── 2. Generate cell resources from template
├── 3. Review generated resources
└── 4. Create First PR (core infrastructure)

Phase 2: Ansible Configuration (infra-ansible)
├── 5. Generate cell resources from template
├── 5a. Update Prometheus ECS discovery configuration
├── 5b. Update platform (engager) configuration in site.engager.yml
└── 5c. Update cell count variable in all.yml

Phase 3: CI Job Configuration (infra-ci)
├── 6. Update getCellIds function
└── 7. Create PR for CI configuration

Phase 4: Initial Deployment
├── 8. Merge and deploy First PR
├── 9. Deploy Platform Backend for cell
├── 10. Deploy EventHub for cell
├── 11. Deploy monitoring agents
└── 12. Run Prometheus deployment job

Phase 5: Final Infrastructure (infra-terraform)
├── 13. Create Third PR (Update default EventHub CloudFront)
└── 14. Create Second PR (API Gateway & CloudFront)
```

## Phase 1: Infrastructure Template Creation (infra-terraform)

### Step 1: Prepare Python Environment

Navigate to the infra-terraform repository and set up the Python virtual environment:

```bash
cd infra-terraform
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

**Verification**: Ensure `copier` command is available:
```bash
copier --version
```

### Step 2: Generate Cell Resources from Template

Run the make cell command with the cell ID and environment path:

```bash
make cell cell_id=<cell-id> env=<env-path> defaults=true
make fmt
```

**Example**:
```bash
# Create cell 002 in NA1 production
make cell cell_id=002 env=env/ic/na1/prod defaults=true
make fmt
```

**What Happens**:
- Copier reads the template from `templates/dx_cell/`
- Generates terragrunt configurations for all cell resources
- Creates `.copier-answers-cell-<cell-id>.yml` with your configuration choices
- Prompts for resource sizing (instance types, shard counts) unless `defaults=true`
- Runs `make fmt` to format all generated Terraform files

**Interactive Prompts** (if not using `defaults=true`):

You'll be asked to configure:

1. **ElastiCache Platform Tracked**:
   - Instance type (default: `cache.m6g.xlarge`)
   - Number of shards (default: 1, min: 1, max: 3)

2. **ElastiCache Platform**:
   - Instance type (default: `cache.m6g.xlarge`)
   - Number of shards (default: 1, min: 1, max: 3)

3. **ElastiCache EventHub**:
   - Instance type (default: `cache.m6g.xlarge`)
   - Number of shards (default: 1, min: 1, max: 3)

4. **ElastiCache Visitors**:
   - Instance type (default: `cache.m6g.xlarge`)
   - Number of shards (default: 1, min: 1, max: 3)

5. **ECS Cluster**:
   - Minimum instances (default: 2)
   - Maximum instances (default: 20)

**Available Instance Types**:
- `cache.m6g.large`, `cache.m6g.xlarge`, `cache.m6g.2xlarge`, `cache.m6g.4xlarge`, `cache.m6g.8xlarge`
- `cache.r5.large`, `cache.r5.xlarge`, `cache.r5.2xlarge`, `cache.r5.4xlarge`, `cache.r5.8xlarge`

### Step 3: Review Generated Resources

List all generated files for the new cell:

```bash
find <env-path> -type f -name "*<cell-id>*"
```

**Example**:
```bash
find env/ic/na1/prod -type f -name "*002*"
```

**Expected Generated Resources**:

```
<env-path>/
├── .copier-answers-cell-<cell-id>.yml        # Configuration choices
├── aws_alb/
│   ├── alb_internal_<cell-id>/terragrunt.hcl  # Internal ALB
│   └── alb_platform_<cell-id>/terragrunt.hcl  # Platform ALB
├── aws_nlb/
│   ├── nlb_platform_<cell-id>/terragrunt.hcl        # Platform NLB
│   └── nlb_platform_public_<cell-id>/terragrunt.hcl # Public NLB
├── aws_ecs_cluster/
│   └── platform_<cell-id>/terragrunt.hcl      # ECS cluster
├── aws_elasticache/
│   ├── platform-<cell-id>/terragrunt.hcl      # Platform cache
│   ├── platform-tracked-<cell-id>/terragrunt.hcl # Tracked cache
│   ├── platform-visitors-<cell-id>/terragrunt.hcl # Visitors cache
│   └── eventhub-<cell-id>/terragrunt.hcl      # EventHub cache
├── aws_kinesis/
│   └── platform-<cell-id>/terragrunt.hcl      # Kinesis stream
├── aws_api_gateway/
│   ├── eventhub_<cell-id>/terragrunt.hcl      # EventHub gateway
│   └── eventhub-api_<cell-id>/terragrunt.hcl  # EventHub API gateway
└── aws_cloudfront/
    ├── event-hub-<cell-id>/terragrunt.hcl     # EventHub CloudFront
    └── event-hub-api-<cell-id>/terragrunt.hcl # EventHub API CloudFront
```

**Review Configuration**:
```bash
cat <env-path>/.copier-answers-cell-<cell-id>.yml
```

This file contains all the sizing decisions made during generation.

### Step 4: Create First PR (Core Infrastructure)

**CRITICAL**: The deployment must be split into TWO pull requests due to dependency ordering.

**First PR Contents**: Include ALL resources EXCEPT:
- `aws_api_gateway/eventhub_<cell-id>/`
- `aws_api_gateway/eventhub-api_<cell-id>/`
- `aws_cloudfront/event-hub-<cell-id>/`
- `aws_cloudfront/event-hub-api-<cell-id>/`

**Why Split?**
The API Gateway and CloudFront resources depend on EventHub services being deployed first. If included in the first PR, Terraform will fail because it cannot find the EventHub deployment endpoint.

**Git Workflow for First PR**:

```bash
# Create feature branch
git checkout -b add-cell-<cell-id>-<environment>

# Stage files for first PR (example for cell 002 in prod)
git add env/ic/na1/prod/.copier-answers-cell-002.yml
git add env/ic/na1/prod/aws_alb/
git add env/ic/na1/prod/aws_nlb/
git add env/ic/na1/prod/aws_ecs_cluster/
git add env/ic/na1/prod/aws_elasticache/
git add env/ic/na1/prod/aws_kinesis/

# DO NOT add aws_api_gateway/ or aws_cloudfront/ yet!

# Commit
git commit -m "$(cat <<'EOF'
Add cell <cell-id> infrastructure for <environment> (phase 1)

Description: Add core infrastructure resources for new cell <cell-id>
Possible impact: New compute and data resources in <environment>

---
## Summary
- Add ECS cluster, load balancers, ElastiCache, and Kinesis for cell <cell-id>
- Phase 1 of 2-phase deployment (excludes API Gateway and CloudFront)

## Resources Created
- ECS Cluster: platform_<cell-id>
- ALB: alb_platform_<cell-id>, alb_internal_<cell-id>
- NLB: nlb_platform_<cell-id>, nlb_platform_public_<cell-id>
- ElastiCache: platform-<cell-id>, eventhub-<cell-id>, platform-visitors-<cell-id>, platform-tracked-<cell-id>
- Kinesis: platform-<cell-id>

## Configuration
Instance types and shard counts configured in .copier-answers-cell-<cell-id>.yml

## Deployment Notes
After merging this PR:
1. Update infra-ci getCellIds function
2. Deploy Platform Backend and EventHub for cell <cell-id>
3. Deploy monitoring agents
4. Run Prometheus deployment job
5. Then merge Phase 2 PR (API Gateway & CloudFront)

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>
EOF
)"

# Push and create PR
git push -u origin add-cell-<cell-id>-<environment>
gh pr create --title "Add cell <cell-id> infrastructure for <environment> (phase 1)" \
  --body "$(cat <<'EOF'
Description: Add core infrastructure resources for new cell <cell-id>
Possible impact: New compute and data resources in <environment>

---
## Summary
Phase 1 of cell <cell-id> deployment - includes core infrastructure only.

## Resources Included
✅ ECS Cluster
✅ Load Balancers (ALB, NLB)
✅ ElastiCache clusters
✅ Kinesis streams

## Resources Excluded (Phase 2)
❌ API Gateway (depends on EventHub deployment)
❌ CloudFront distributions (depends on EventHub deployment)

## Next Steps After Merge
1. Update infra-ci getCellIds function
2. Deploy Platform Backend for cell <cell-id>
3. Deploy EventHub for cell <cell-id>
4. Deploy monitoring agents
5. Run Prometheus deployment job
6. Create and merge Phase 2 PR

🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
)"
```

## Phase 2 : Ansible Configuration (infra-ansible)

### Step 5: Generate Cell Resources from Template

Run the make cell command with the cell ID and environment path:

```bash
make cell cell_id=<cell-id> env=<env-path> defaults=true
```

**Example**:
```bash
# Create cell 002 in NA1 production
make cell cell_id=002 env=inv/ic/na1/prod defaults=true
```

**What Happens**:
- Copier reads the template from `templates/dx_cell/`
- Generates ansible configurations for all cell resources
- Creates `.copier-answers-cell-<cell-id>.yml` with your configuration choices

### Step 5a: Update Prometheus ECS Discovery Configuration

**IMPORTANT**: The Prometheus monitoring system needs to know about the new cell's ECS cluster to discover and monitor services running in it.

Navigate to the environment's prometheus inventory configuration:

```bash
cd infra-ansible
vi <inventory-path>/group_vars/tag_site_prometheus/all.yml
```

**Example**:
```bash
vi inv/ic/ca1/prod/group_vars/tag_site_prometheus/all.yml
```

**Add or Update `prometheus_ecs_discovery_clusters`**:

The default configuration is in `roles/prometheus/defaults/main/main.yml`:
```yaml
prometheus_ecs_discovery_clusters:
  - "{{ all_environment_prefix }}-bot-builder"
  - "{{ all_environment_prefix }}-channels"
  - "{{ all_environment_prefix }}-microservices"
  - "{{ all_environment_prefix }}-platform"
```

You need to override this in the inventory file to add the new cell's ECS cluster:

```yaml
prometheus_ecs_discovery_clusters:
  - "{{ all_environment_prefix }}-bot-builder"
  - "{{ all_environment_prefix }}-channels"
  - "{{ all_environment_prefix }}-microservices"
  - "{{ all_environment_prefix }}-platform"
  - "{{ all_environment_prefix }}-platform-<cell-id>"  # ← ADD THIS
```

**Real Example for Cell 001 in CA1 Production**:

```yaml
prometheus_ecs_discovery_clusters:
  - "am-de-bot-builder"
  - "am-de-channels"
  - "am-de-microservices"
  - "am-de-platform"
  - "am-de-platform-001"  # New cell 001
```

**Important Notes**:
- Replace `<cell-id>` with your 3-digit cell ID (e.g., `001`, `002`)
- The `all_environment_prefix` variable expands to the environment prefix (e.g., `am-de-` for CA1 prod, `ao-de-` for NA1 prod). Do not expand them!
- If the file doesn't already override `prometheus_ecs_discovery_clusters`, you need to create the override with all clusters including the new one
- This enables Prometheus to automatically discover and scrape metrics from services running in the new cell's ECS cluster

**Verification**:
```bash
# Check YAML syntax
ansible-playbook --syntax-check -i <inventory> playbooks/deploy-prometheus.yml

# Preview what would change (dry run)
ansible-playbook -i <inventory> playbooks/deploy-prometheus.yml --check --diff
```

### Step 5b: Update Platform (Engager) Configuration

**IMPORTANT**: The platform-backend (engager) requires manual configuration updates in `site.engager.yml` to support the new cell.

Navigate to the environment's `site.engager.yml` file:

```bash
cd infra-ansible
vi <inventory-path>/group_vars/tag_env_<env>/site.engager.yml
```

**Example**:
```bash
vi inv/ic/ca1/prod/group_vars/tag_env_prod/site.engager.yml
```

**Required Updates**:

You need to add cell-specific configurations in **three sections**:

#### 1. Redis Configuration (Main Platform)

Find the `engager_backend_nette_config.parameters.redis` section and add the new cell configuration:

```yaml
redis:
  connectionString: 'tcp://clustercfg.<env-prefix>-platform-valkey.<cluster-id>.<aws-region>.cache.amazonaws.com:6379'
  useSingleConnection: true
  useRelay: true
  useRelayClusterRedisClient: true
  cells:
    cell-default:
      connectionString: 'tcp://clustercfg.<env-prefix>-platform-valkey.<cluster-id>.<aws-region>.cache.amazonaws.com:6379'
      useSingleConnection: true
      useRelay: true
      useRelayClusterRedisClient: true
    cell-<cell-id>:  # ← ADD THIS
      connectionString: 'tcp://clustercfg.<env-prefix>-platform-valkey-<cell-id>.<cluster-id>.<aws-region>.cache.amazonaws.com:6379'
      useSingleConnection: true
      useRelay: true
      useRelayClusterRedisClient: true
```

#### 2. Visitors Redis Configuration

Find the `engager_backend_visitors_nette_config_override.parameters.redis` section and add the new cell:

```yaml
engager_backend_visitors_nette_config_override:
  parameters:
    redis:
      connectionString: 'tcp://clustercfg.<env-prefix>-platform-visitors-valkey.<cluster-id>.<aws-region>.cache.amazonaws.com:6379'
      cells:
        cell-default:
          connectionString: 'tcp://clustercfg.<env-prefix>-platform-visitors-valkey.<cluster-id>.<aws-region>.cache.amazonaws.com:6379'
        cell-<cell-id>:  # ← ADD THIS
          connectionString: 'tcp://clustercfg.<env-prefix>-platform-visitors-valkey-<cell-id>.<cluster-id>.<aws-region>.cache.amazonaws.com:6379'
```

#### 3. EventHub Configuration

Find the `engager_backend_nette_config.parameters.eventHub` section and add the new cell:

```yaml
eventHub:
  streamName: "{{ engager_backend_kinesis_event_hub_name }}"
  websocketUrl: "{{ engager_backend_event_hub_websocket_url }}"
  cells:
    cell-default:
      streamName: "{{ engager_backend_kinesis_event_hub_name }}"
      websocketUrl: "{{ engager_backend_event_hub_websocket_url }}"
    cell-<cell-id>:  # ← ADD THIS
      streamName: "{{ engager_backend_kinesis_event_hub_name }}-<cell-id>"
      websocketUrl: "{{ engager_backend_event_hub_websocket_url_<cell-id> }}"
```

#### 4. EventHub WebSocket URL Variable

Add a new variable at the top level of the file (near other `engager_backend_event_hub_websocket_url` variables):

```yaml
engager_backend_event_hub_websocket_url_<cell-id>: "wss://eventhub-de-{{ all_area_id }}-cell<cell-id>.niceincontact.com"
```

**Real Example for Cell 001 in CA1 Production**:

```yaml
# At top level (around line 35)
engager_backend_event_hub_websocket_url_001: "wss://eventhub-de-{{ all_area_id }}-cell001.niceincontact.com"

# In engager_backend_visitors_nette_config_override section (around line 48)
engager_backend_visitors_nette_config_override:
  parameters:
    redis:
      connectionString: 'tcp://clustercfg.am-de-platform-visitors-valkey.s6sxcq.ca-central-1.cache.amazonaws.com:6379'
      cells:
        cell-default:
          connectionString: 'tcp://clustercfg.am-de-platform-visitors-valkey.s6sxcq.ca-central-1.cache.amazonaws.com:6379'
        cell-001:
          connectionString: 'tcp://clustercfg.am-de-platform-visitors-valkey-001.s6sxcq.ca-central-1.cache.amazonaws.com:6379'

# In engager_backend_nette_config.parameters.redis section (around line 303)
    redis:
      connectionString: 'tcp://clustercfg.am-de-platform-valkey.s6sxcq.ca-central-1.cache.amazonaws.com:6379'
      useSingleConnection: true
      useRelay: true
      useRelayClusterRedisClient: true
      cells:
        cell-default:
          connectionString: 'tcp://clustercfg.am-de-platform-valkey.s6sxcq.ca-central-1.cache.amazonaws.com:6379'
          useSingleConnection: true
          useRelay: true
          useRelayClusterRedisClient: true
        cell-001:
          connectionString: 'tcp://clustercfg.am-de-platform-valkey-001.s6sxcq.ca-central-1.cache.amazonaws.com:6379'
          useSingleConnection: true
          useRelay: true
          useRelayClusterRedisClient: true

# In engager_backend_nette_config.parameters.eventHub section (around line 511)
    eventHub:
      streamName: "{{ engager_backend_kinesis_event_hub_name }}"
      websocketUrl: "{{ engager_backend_event_hub_websocket_url }}"
      cells:
        cell-default:
          streamName: "{{ engager_backend_kinesis_event_hub_name }}"
          websocketUrl: "{{ engager_backend_event_hub_websocket_url }}"
        cell-001:
          streamName: "{{ engager_backend_kinesis_event_hub_name }}-001"
          websocketUrl: "{{ engager_backend_event_hub_websocket_url_001 }}"
```

**How to Get Connection Strings**:

```bash
# Get ElastiCache cluster endpoint for platform Redis
aws elasticache describe-cache-clusters \
  --cache-cluster-id <env-prefix>-platform-valkey-<cell-id> \
  --show-cache-node-info \
  --region <region> \
  --query 'CacheClusters[0].ConfigurationEndpoint.Address'

# Get ElastiCache cluster endpoint for visitors Redis
aws elasticache describe-cache-clusters \
  --cache-cluster-id <env-prefix>-platform-visitors-valkey-<cell-id> \
  --show-cache-node-info \
  --region <region> \
  --query 'CacheClusters[0].ConfigurationEndpoint.Address'
```

**Important Notes**:
- **Only add cell configuration if the environment uses cells**. Environments without cells (like NA1 prod) don't have the `cells:` subsection - check the file first!
- Replace `<env-prefix>` with the actual environment prefix (e.g., `am-de-` for CA1 prod, `ao-de-` for NA1 prod). infra-ansible inventory may define this as `all_environment_prefix`.
- Replace `<cluster-id>` with the actual ElastiCache cluster ID (e.g., `s6sxcq` for CA1)
- Replace `<region>` with repository region code (e.g., `ca1` for CA1, `uk1` for UK1)
- Replace `<aws-region>` with the AWS region code (e.g., `ca-central-1` for CA1, `us-west-2` for UK1). infra-ansible may define this as `all_region`
- Replace `<cell-id>` with your 3-digit cell ID (e.g., `001`, `002`)

### Step 5c: Update Cell Count Variable

**CRITICAL**: The `all_cell_count` variable must be updated to reflect the total number of cells in the environment.

Navigate to the environment's `all.yml` file:

```bash
cd infra-ansible
vi <inventory-path>/group_vars/all/all.yml
```

**Example**:
```bash
vi inv/ic/uk1/prod/group_vars/all/all.yml
```

**Update the `all_cell_count` variable**:

Find the `all_cell_count` variable and increment it by 1:

```yaml
# Before (with default cell only)
all_cell_count: 1

# After (with default cell + cell 001)
all_cell_count: 2
```

**Important Notes**:
- The count includes the default cell, so for the first numbered cell (001), the count should be 2
- For the second numbered cell (002), the count should be 3, etc.
- This variable is used by platform-backend to configure cell-based routing

**Example Values**:
- **1 cell** (default only): `all_cell_count: 1`
- **2 cells** (default + 001): `all_cell_count: 2`
- **3 cells** (default + 001 + 002): `all_cell_count: 3`

**Verification**:
```bash
# Check YAML syntax
ansible-playbook --syntax-check -i <inventory> playbooks/deploy-platform-backend.yml

# Preview what would change (dry run)
ansible-playbook -i <inventory> playbooks/deploy-platform-backend.yml --check --diff
```

## Phase 3: CI Job Configuration (infra-ci)

### Step 6: Update getCellIds Function

Navigate to the infra-ci repository and locate the environment file:

```bash
cd infra-ci
```

**Find the Environment File**:
```bash
# Pattern: src/jobdsl/jobs/deploy/<category>/<region>/Environment.groovy
# Example for IC NA1:
vi src/jobdsl/jobs/deploy/ic/na1/Environment.groovy
```

**Update getCellIds Function**:

Find the `getCellIds` function and add the new cell ID to the range:

**Before** (example with 1 existing cell):
```groovy
List getCellIds(env) {
  return ['default', ''] + (1..1).collect { String.format("%03d", it) }
}
```

**After** (adding cell 002):
```groovy
List getCellIds(env) {
  return ['default', ''] + (1..2).collect { String.format("%03d", it) }
}
```

**What This Does**:
- Generates Jenkins deployment jobs for each cell
- Creates jobs like `platform-backend-deploy-<cell-id>` and `eventhub-deploy-<cell-id>`
- Enables automated deployment to the new cell

**Git Workflow**:

```bash
# Create feature branch
git checkout -b add-cell-<cell-id>-jenkins-jobs

# Stage changes
git add src/jobdsl/jobs/deploy/<category>/<region>/Environment.groovy

# Commit
git commit -m "$(cat <<'EOF'
Add Jenkins deployment jobs for cell <cell-id>

Description: Configure CI jobs for new cell <cell-id>
Possible impact: Jenkins job configuration

---
## Summary
Update getCellIds function to include cell <cell-id> deployment jobs

## Changes
- Modified: src/jobdsl/jobs/deploy/<category>/<region>/Environment.groovy
- Added cell <cell-id> to the cell ID range

## Jobs Created
- platform-backend-deploy-<cell-id>
- eventhub-deploy-<cell-id>
- And other cell-specific deployment jobs

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>
EOF
)"

# Push and create PR
git push -u origin add-cell-<cell-id>-jenkins-jobs
gh pr create --title "Add Jenkins deployment jobs for cell <cell-id>" \
  --body "Configure CI deployment jobs for new cell"
```

## Phase 3: Initial Deployment

### Step 7: Merge and Deploy First PR

1. **Wait for PR approval and checks**
2. **Merge the first infra-terraform PR**
3. **Monitor Jenkins deployment** 

### Step 8: Deploy Platform Backend for Cell
<env> = environment (e.g., `prod`, `staging`)

Use Jenkins job or manual deployment:

**Jenkins**: Run `platform-backend-<env>-deploy-container` job with CELL_ID parameter set to `<cell-id>`


### Step 9: Deploy EventHub for Cell

**Jenkins**: Run `lambda-event-hub-<env>-deploy`  job with CELL_ID parameter set to `<cell-id>`

### Step 10: Deploy Monitoring Agents

Deploy monitoring agents to the new cell resources:

**Jenkins**: Run `infra-ecs-monitoring-agents-<env>`  job

### Step 11: Run Prometheus Deployment Job

Update Prometheus configuration to monitor new cell resources:

**Jenkins**: Run the Prometheus deployment job for the environment

**What This Does**:
- Deploys the updated Prometheus configuration that includes the new cell's ECS cluster (from Step 5a)
- Enables automatic discovery and scraping of metrics from services running in the new cell
- Adds scrape configurations for the new cell's metrics endpoints

**Verification**:
After deployment, check Prometheus UI to verify the new cell's targets are being discovered and scraped.

## Phase 5: Final Infrastructure (infra-terraform)

### Step 13: Create Third PR (Update Default EventHub CloudFront)

**CRITICAL**: Create a separate PR to update the default EventHub CloudFront to exclude the new cell from its domain loop.

**Why a Separate PR?**: This change is independent and doesn't depend on EventHub being deployed. It's a preventive measure to avoid domain conflicts and can be merged at any time.

Navigate to the default event-hub CloudFront configuration:

```bash
cd infra-terraform
vi env/ic/<region>/<env>/aws_cloudfront/event-hub/terragrunt.hcl
```

**Example**:
```bash
vi env/ic/uk1/prod/aws_cloudfront/event-hub/terragrunt.hcl
```

**Update the configuration to exclude cell 001**:

**Before** (without cells):
```hcl
locals {
  area_id = include.root.locals.area_id
}

inputs = {
  origin_behavior = {
    path_pattern    = "*"
    allowed_methods = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods  = ["GET", "HEAD"]

    target_origin_id = "eventhub-de-${local.area_id}"
  }
}
```

**After** (excluding cell 001):
```hcl
locals {
  area_id                  = include.root.locals.area_id
  cell_count               = 15
  cell_ids                 = [for i in range(2, local.cell_count + 1) : format("%03d", i)]
  host_prefix              = "eventhub-de-${local.area_id}"
  route53_zone_name_public = include.root.locals.route53_zone_name_public
}

inputs = {
  domain_aliases = concat(
    ["${local.host_prefix}.${local.route53_zone_name_public}"],
    [for id in local.cell_ids : "${local.host_prefix}-cell${id}.${local.route53_zone_name_public}"],
  )

  origin_behavior = {
    path_pattern    = "*"
    allowed_methods = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods  = ["GET", "HEAD"]

    target_origin_id = "eventhub-de-${local.area_id}"
  }
}
```

**What This Does**:
- `cell_count = 15`: Maximum number of cells (adjust as needed)
- `cell_ids = [for i in range(2, local.cell_count + 1) : ...]`: Generates cell IDs from 002 to 015, **excluding 001**
- `domain_aliases`: Adds domain aliases for the default EventHub plus all cells from 002 onwards
- This prevents domain conflicts between the default CloudFront and cell 001's dedicated CloudFront

**Why This Is Necessary**:
- Each cell has its own dedicated CloudFront distribution (e.g., `event-hub-001`)
- The default CloudFront should NOT include cell 001's domain in its aliases
- Starting the loop at 002 ensures cell 001's domain (`eventhub-de-uk1-cell001.niceincontact.com`) is only served by the cell-specific CloudFront

**Important Notes**:
- Only the `event-hub` (not `event-hub-api`) CloudFront needs this update
- Adjust `cell_count` to a reasonable maximum (15 is typical)

**Git Workflow for Phase 3 PR**:

```bash
cd infra-terraform
git checkout master
git pull
git checkout -b add-cell-<cell-id>-<environment>-phase3

# Stage only the event-hub CloudFront update
git add env/ic/<region>/<env>/aws_cloudfront/event-hub/terragrunt.hcl

# Commit
git commit -m "$(cat <<'EOF'
Update default EventHub CloudFront to exclude cell <cell-id> (phase 3)

Description: Prevent domain conflicts by excluding cell <cell-id> from default CloudFront
Possible impact: EventHub CloudFront domain aliases

---
## Summary
- Update default EventHub CloudFront configuration to exclude cell <cell-id>
- Prevents domain alias conflicts between default and cell-specific CloudFront

## Changes Made
- Modified: aws_cloudfront/event-hub/terragrunt.hcl
- Added cell_count and cell_ids configuration
- cell_ids loop starts from <next-cell> (excluding <cell-id>)

## Why This Is Necessary
Each cell has its own dedicated CloudFront distribution. The default CloudFront
should NOT include cell <cell-id> domain in its aliases to prevent conflicts.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>
EOF
)"

# Push and create PR
git push -u origin add-cell-<cell-id>-<environment>-phase3
gh pr create --title "Update default EventHub CloudFront to exclude cell <cell-id> (phase 3)" \
  --body "Prevent domain conflicts by excluding cell <cell-id> from default CloudFront"
```

**Merge Order**: This PR can be merged independently at any time. Recommended order:
1. Phase 1 (core infrastructure)
2. **Phase 3 (this PR)** - CloudFront update
3. Phase 2 (API Gateway & CloudFront for cell)

### Step 14: Create Second PR (API Gateway & CloudFront)

Now that EventHub is deployed, we can add the API Gateway and CloudFront resources.

**Git Workflow**:

```bash
cd infra-terraform
git checkout add-cell-<cell-id>-<environment>

# If the branch was deleted after merge, create new one from master
git checkout master
git pull
git checkout -b add-cell-<cell-id>-<environment>-phase2

# Stage the cell-specific resources (NOT the default event-hub)
git add env/ic/na1/prod/aws_api_gateway/eventhub_<cell-id>/
git add env/ic/na1/prod/aws_api_gateway/eventhub-api_<cell-id>/
git add env/ic/na1/prod/aws_cloudfront/event-hub-<cell-id>/
git add env/ic/na1/prod/aws_cloudfront/event-hub-api-<cell-id>/

# Commit
git commit -m "$(cat <<'EOF'
Add cell <cell-id> API Gateway and CloudFront (phase 2)

Description: Add API Gateway and CloudFront for cell <cell-id>
Possible impact: EventHub API routing and CDN distribution

---
## Summary
- Phase 2 of cell <cell-id> deployment
- Add API Gateway and CloudFront resources now that EventHub is deployed

## Resources Created
- API Gateway: eventhub_<cell-id>, eventhub-api_<cell-id>
- CloudFront: event-hub-<cell-id>, event-hub-api-<cell-id>

## Prerequisites
✅ Phase 1 infrastructure deployed
✅ Platform Backend deployed for cell <cell-id>
✅ EventHub deployed for cell <cell-id>
✅ Monitoring configured
✅ Phase 3 PR merged (default CloudFront updated)

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>
EOF
)"

# Push and create PR
git push -u origin add-cell-<cell-id>-<environment>-phase2
gh pr create --title "Add cell <cell-id> API Gateway and CloudFront (phase 2)" \
  --body "$(cat <<'EOF'
Description: Add API Gateway and CloudFront for cell <cell-id>
Possible impact: EventHub API routing and CDN distribution

---
## Summary
Phase 2 of cell <cell-id> deployment - completes the infrastructure.

## Resources Included
✅ API Gateway for EventHub
✅ CloudFront distributions for EventHub

## Prerequisites Met
✅ Phase 1 infrastructure deployed
✅ Platform Backend deployed for cell <cell-id>
✅ EventHub deployed for cell <cell-id>
✅ Monitoring agents deployed
✅ Prometheus configuration updated

🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
)"
```

**Merge and Deploy**:
1. Wait for PR approval
2. Merge the PR
3. Monitor deployment jobs in Jenkins

## Post-Deployment Verification

### Verify Cell Resources

1. **Check ECS Cluster**:
```bash
aws ecs describe-clusters --clusters platform_<cell-id>
```

2. **Check ElastiCache Clusters**:
```bash
aws elasticache describe-cache-clusters | grep <cell-id>
```

3. **Check Load Balancers**:
```bash
aws elbv2 describe-load-balancers | grep <cell-id>
```

4. **Check API Gateway**:
```bash
aws apigateway get-rest-apis | grep eventhub_<cell-id>
```

5. **Check CloudFront Distributions**:
```bash
aws cloudfront list-distributions | grep event-hub-<cell-id>
```

### Verify Deployments

1. **Check Platform Backend is running**:
```bash
aws ecs list-tasks --cluster platform_<cell-id>
```

2. **Check EventHub is running**:
```bash
aws ecs list-services --cluster platform_<cell-id> | grep eventhub
```

3. **Verify monitoring in Prometheus**:
- Navigate to Prometheus UI
- Search for metrics with label `cell_id="<cell-id>"`

### Test Cell Functionality

1. **Send test request through API Gateway**
2. **Verify logs in CloudWatch** for cell-specific log groups
3. **Check Kibana** for application logs from the new cell
4. **Verify cache operations** in ElastiCache

## Updating an Existing Cell

To update an existing cell's configuration (e.g., change instance types, shard counts):

```bash
cd infra-terraform
source .venv/bin/activate

# Run make cell again with the same cell_id
make cell cell_id=<cell-id> env=<env-path>

# Copier will detect existing .copier-answers file and run in update mode
# Review changes
git diff

# Create PR with changes
git checkout -b update-cell-<cell-id>-config
git add <changed-files>
git commit -m "Update cell <cell-id> configuration"
git push -u origin update-cell-<cell-id>-config
gh pr create --title "Update cell <cell-id> configuration"
```

## Important Notes

### DO NOT Include in First PR
- `aws_api_gateway/eventhub*_<cell-id>/` - Will fail without EventHub deployed
- `aws_cloudfront/event-hub*-<cell-id>/` - Will fail without EventHub deployed

### CloudFront Default DNS Record
After creating a new cell, remember to remove the default DNS record from EventHub CloudFront state if one exists. This is mentioned in the Makefile output.

### State File Management
- Each Terragrunt module has its own state file in S3
- State files are versioned for recovery
- Use `terragrunt state list` to inspect resources in a module

### Parallel Execution
For faster deployment, you can use Terragrunt's parallelism:
```bash
terragrunt run-all apply --terragrunt-parallelism 10
```

## Troubleshooting

### Issue: Copier command not found
**Solution**: Ensure you've activated the venv and installed requirements:
```bash
source .venv/bin/activate
pip install -r requirements.txt
```

### Issue: API Gateway deployment fails
**Cause**: EventHub not deployed yet
**Solution**: Ensure you've completed Phase 3 (steps 8-11) before creating the second PR

### Issue: Terraform state lock
**Cause**: Another deployment is running
**Solution**: Wait for the other deployment to finish, or break the lock if it's stale:
```bash
terragrunt force-unlock <lock-id>
```

### Issue: ECS service fails to start
**Cause**: Health checks failing or resource constraints
**Solution**:
1. Check CloudWatch logs for the service
2. Check Kibana for application errors
3. Verify resource sizing is adequate
4. Check security group rules

### Issue: Jenkins job not appearing
**Cause**: infra-ci PR not merged or DSL seed job not run
**Solution**:
1. Ensure infra-ci PR is merged
2. Run the `infra-dsl-seed` job in Jenkins to regenerate job configurations

## Common Issues

### Missing Environment Path
```bash
Path 'env/wrong/path' is incorrect, use path to some existing environment
```
**Solution**: Verify the environment path exists and contains `environment.hcl`:
```bash
ls -la env/ic/na1/prod/environment.hcl
```

### Invalid Cell ID Format
```bash
Value must be a 3-digit numeric string
```
**Solution**: Cell ID must be exactly 3 digits: `001`, `002`, not `1` or `02`

### Terraform Dependency Errors
```bash
Error: Resource not found: eventhub-<cell-id>
```
**Solution**: This is expected if API Gateway is deployed before EventHub. Follow the two-phase deployment process.

## Reference

### Key Files

**infra-terraform**:
- `templates/dx_cell/` - Copier template for cell resources
- `templates/dx_cell/copier.yml` - Template configuration and prompts
- `templates/dx_cell/README.md` - Template documentation
- `Makefile` - Contains `make cell` command
- `env/<category>/<region>/<env>/.copier-answers-cell-<cell-id>.yml` - Generated configuration

**infra-ci**:
- `src/jobdsl/jobs/deploy/<category>/<region>/Environment.groovy` - Cell deployment job configuration

### Related Documentation
- [infra-terraform README](../../repos/infra-terraform/README.md) - Main terraform repository documentation
- [infra-ci README](../../repos/infra-ci/README.md) - CI job configuration documentation
- [Terragrunt Documentation](https://terragrunt.gruntwork.io/) - Terragrunt usage and patterns

### Related Skills
- `infra-terraform-add-cell` - Basic cell creation (superseded by this skill)
- `infra-terraform-create-prs` - Creating infrastructure PRs with proper workflow
