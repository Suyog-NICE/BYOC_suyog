---
name: "DFI EKS Deployment Configuration"
description: "Generate and manage Helm values configuration for deploying DFI (Digital First Infrastructure) applications to EKS clusters in new regions"
when_to_use: "When deploying a DFI application (digibeat, digimiddleware, digipro) to a new AWS region/environment and need to create the Helm values YAML configuration"
allowed-tools: "Read, Edit, Write, Bash, Grep, Glob, AskUserQuestion"
---

# DFI EKS Deployment Configuration

## Purpose

This skill guides you through creating Helm values configuration files for deploying DFI applications to EKS clusters. These configurations are stored in the `acddevops-kubernetes-charts` repository and define environment-specific settings for each region.

## When to Use This Skill

Use this skill when:
- Deploying a DFI application to a new AWS region (e.g., na3, uk3, za1)
- Creating environment-specific configuration for EKS-based services
- Setting up digibeat, digimiddleware, or digipro in a new area/region

## Prerequisites

Before starting, gather the following information:
- **Repository access**: `inContact/acddevops-kubernetes-charts`
- **Application name**: e.g., "digibeat", "digimiddleware", "digipro"
- **Environment details**: From the region deployment Confluence page

## Required Inputs

### Environment Configuration

| Parameter | Example | Description | Source |
|-----------|---------|-------------|--------|
| `areaID` | `na3` | CXone Area ID | Confluence environment details page |
| `regionID` | `acva` | Region identifier (short code) | Confluence environment details page |
| `awsRegion` | `us-east-1` | AWS region where EKS cluster is deployed | Confluence environment details page |
| `awsAccountID` | `980921754709` | AWS account ID for the environment | Confluence environment details page |
| `environment` | `prod` | Environment type (dev/test/staging/prod) | Confluence environment details page |

### Application Configuration

| Parameter | Example | Description |
|-----------|---------|-------------|
| `repository` | `563770389081.dkr.ecr.eu-west-2.amazonaws.com/dfi-digibeat` | Full ECR repository path (region must match awsRegion) |
| `imageTag` | `v25.3.4` | Docker image tag to deploy (can be different per application) |
| `replicaCount` | `1` | Number of pod replicas (default: 1) |

**IMPORTANT**: Each application (digibeat, digimiddleware, digipro) can have different image tags. Always ask for the specific tag for each application separately.

### Application-Specific Configuration

**Digimiddleware Additional Parameters:**
| Parameter | Example | Description |
|-----------|---------|-------------|
| `syncServiceUrlEnding` | `nicecxone-sov2.uk` | Domain suffix for sync service endpoint |

**Digipro Additional Parameters:**
| Parameter | Example | Description |
|-----------|---------|-------------|
| `twoLetterRegionID` | `lo` | Two-letter region ID for Kinesis Firehose compatibility |

### Service-Specific Arguments

Each DFI application has specific command-line arguments. These typically include:
- Service endpoints (digimiddleware, digipro URLs)
- Debug addresses
- AWS region settings
- Kinesis stream names
- Timeout configurations

## Workflow

### Step 1: Ask User for Required Information

**CRITICAL**: Do not proceed without gathering all required inputs.

```
I'll help you create the EKS deployment configuration for {APPLICATION}.

Please provide the following information:

**Environment Details** (from Confluence environment details page):
1. Area ID (e.g., na3, uk3, za1)
2. Region ID (e.g., acva, ukma, zapt, u2lo)
3. AWS Region (e.g., us-east-1, eu-west-2)
4. AWS Account ID (e.g., 980921754709)
5. Environment (dev/test/staging/prod)

**Application Configuration for {APPLICATION}**:
6. ECR Repository path (must use same region as AWS Region)
   Example: {awsAccountID}.dkr.ecr.{awsRegion}.amazonaws.com/dfi-{application}
7. Image tag to deploy for {APPLICATION} specifically (e.g., v25.3.4, DE-123456-deployment)
8. Number of replicas (default: 1)

Note: If configuring multiple applications, each can have a different image tag.

Do you have a reference values file I should base this on?
```

Use the **AskUserQuestion** tool to gather this information.

**When configuring multiple applications**: Ask for all image tags upfront - each application can have a different version.

### Step 2: Clone/Access Repository

```bash
# Check if repository exists in repos/
cd repos/
if [ ! -d "acddevops-kubernetes-charts" ]; then
  gh repo clone inContact/acddevops-kubernetes-charts
fi
cd acddevops-kubernetes-charts
git fetch --all
git checkout main
git pull origin main
```

### Step 3: Validate ECR Repository Region

**CRITICAL**: The ECR repository region **MUST always match** the AWS region.

```bash
# ECR repository format
# {accountID}.dkr.ecr.{SAME-AS-AWS-REGION}.amazonaws.com/{path}
```

**Example**:
- AWS Region: `eu-west-2`
- ECR Repository: `563770389081.dkr.ecr.eu-west-2.amazonaws.com/dfi-digibeat` ✅

**Validation**:
```bash
# Extract AWS region from input
awsRegion="eu-west-2"

# Verify ECR repository uses same region
repository="563770389081.dkr.ecr.eu-west-2.amazonaws.com/dfi-digibeat"

# They MUST match
if [[ "$repository" != *".dkr.ecr.$awsRegion."* ]]; then
  echo "ERROR: ECR region must match AWS region ($awsRegion)"
  exit 1
fi
```

**Important**: Do NOT use cross-region ECR repositories. Always use ECR in the same region as the EKS cluster.

### Step 4: Find Reference Configuration

```bash
# Look for existing values files for the same application
ls -la charts/{APPLICATION}/values-*.yaml

# Read a reference file from the same application
cat charts/{APPLICATION}/values-{reference-region}.yaml
```

Read an existing reference file to understand the structure and application-specific arguments.

### Step 5: Generate Values File

Create the values YAML file at: `charts/{APPLICATION}/values-{regionID}.yaml`

**Template Structure**:

```yaml
# These environmental values will be overridden with values from the acddevops-kubernetes-workloads repository.
# These values are filled in here for validating helm templating.
areaID: "{areaID}"
awsAccountID: "{awsAccountID}"
awsRegion: "{awsRegion}"
environment: "{environment}"
regionID: "{regionID}"

replicaCount: {replicaCount}

args:
  # Application-specific arguments - copy from reference file and adjust URLs
  - "--debug.addr=:9700"
  - "--awsRegion={{ .Values.awsRegion }}"
  # ... other service-specific args

podDisruptionBudget:
  minAvailable: 0

image:
  repository: "{repository}"
  pullPolicy: IfNotPresent
  tag: "{imageTag}"

resources:
  requests:
    memory: "500Mi"
    cpu: "100m"
  limits:
    memory: "1000Mi"
    cpu: "200m"
```

### Step 6: Update Service Discovery URLs

**CRITICAL**: DFI applications use Kubernetes service discovery. Update all service URLs to match the new region:

**Pattern**: `{service}-{regionID}.{namespace}.svc.cluster.local:{port}`

**Example**:
```yaml
args:
  - "--digimiddlewareURL=grpc://digi-digimiddleware-{{ .Values.regionID }}.{{ .Release.Namespace }}.svc.cluster.local:9884"
  - "--digiproURL=http://digi-digipro-{{ .Values.regionID }}.{{ .Release.Namespace }}.svc.cluster.local:8085"
  - "--sim.queueURL=http://digi-digibeat-{{ .Values.regionID }}.{{ .Release.Namespace }}.svc.cluster.local:9700"
```

### Step 7: Update Region-Specific Resources

**Kinesis Streams**: Update stream names to include the regionID:

```yaml
args:
  - "--kinesis.stream-name=entitymanagement-digimiddleware-events-stream-test-{{ .Values.regionID }}"
```

**Cluster Names**: Update cluster references if needed:

```yaml
args:
  - "--sim.cluster=shared-eks01-{application}"
```

### Step 8: Create Pull Request

**IMPORTANT**: Do NOT run Helm validation if the user asks to skip it - respect their workflow preferences.

```bash
# OPTIONAL: Validate YAML syntax (skip if user requests)
yamllint charts/{APPLICATION}/values-{regionID}.yaml
```

```bash
# Create feature branch
git checkout -b DE-XXXXX-add-{application}-{regionID}-config

# Add and commit
git add charts/{APPLICATION}/values-{regionID}.yaml
git commit -m "Add {APPLICATION} EKS deployment config for {regionID}

- areaID: {areaID}
- regionID: {regionID}
- awsRegion: {awsRegion}
- environment: {environment}
- image: {repository}:{imageTag}

Part of region deployment: DE-XXXXX

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"

# Push and create PR
git push -u origin DE-XXXXX-add-{application}-{regionID}-config
gh pr create --title "Add {APPLICATION} EKS config for {regionID}" --body "$(cat <<'EOF'
Description: Add Helm values configuration for {APPLICATION} in {regionID} region
Possible impact: EKS deployments, kubernetes-charts repository

---

## Summary
- Added `values-{regionID}.yaml` for {APPLICATION}
- Configured for {areaID}/{regionID} in {awsRegion}
- Environment: {environment}
- Image: {repository}:{imageTag}

## Configuration Details
- **Area ID**: {areaID}
- **Region ID**: {regionID}
- **AWS Region**: {awsRegion}
- **AWS Account**: {awsAccountID}
- **Environment**: {environment}
- **Replicas**: {replicaCount}

## Service Discovery
All service URLs use Kubernetes service discovery with regionID templating:
- digimiddleware: `digi-digimiddleware-{regionID}.namespace.svc.cluster.local`
- digipro: `digi-digipro-{regionID}.namespace.svc.cluster.local`

## Test Plan
- [ ] Validate YAML syntax
- [ ] Validate Helm templating with `helm template`
- [ ] Review with DevOps team
- [ ] Deploy to {environment} and verify connectivity

Part of region deployment epic: DE-XXXXX

🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
)"
```

## Configuration Patterns

### ECR Repository Path Format

```
{awsAccountID}.dkr.ecr.{awsRegion}.amazonaws.com/{repository-path}/{service}
```

**CRITICAL**: The ECR region **MUST match** the AWS region parameter.

**Examples**:
- AWS Region: `us-east-1` → ECR: `980921754709.dkr.ecr.us-east-1.amazonaws.com/acddevops-kubernetes-workloads/digi/dfi-digibeat`
- AWS Region: `eu-west-2` → ECR: `563770389081.dkr.ecr.eu-west-2.amazonaws.com/dfi-digibeat`

### Kubernetes Service Discovery Pattern

```
{service-prefix}-{service-name}-{regionID}.{namespace}.svc.cluster.local:{port}
```

**Examples**:
- `digi-digimiddleware-acva.production.svc.cluster.local:9884`
- `digi-digipro-acva.production.svc.cluster.local:8085`

### Kinesis Stream Naming

```
{purpose}-{component}-events-stream-{environment}-{regionID}
```

**Example**:
- `entitymanagement-digimiddleware-events-stream-test-acva`

## Application-Specific Configurations

### Digibeat

**Default Args**:
```yaml
args:
  - "--sim.coreServerName=FetcherSvc"
  - "--debug.addr=:9700"
  - "--digimiddlewareURL=grpc://digi-digimiddleware-{{ .Values.regionID }}.{{ .Release.Namespace }}.svc.cluster.local:9884"
  - "--digiproURL=http://digi-digipro-{{ .Values.regionID }}.{{ .Release.Namespace }}.svc.cluster.local:8085"
  - "--awsRegion={{ .Values.awsRegion }}"
  - "--sim.queueURL=http://digi-digibeat-{{ .Values.regionID }}.{{ .Release.Namespace }}.svc.cluster.local:9700"
  - "--sim.cluster=shared-eks01-digibeat"
  - "--run.timeout=9s"
  - "--kinesis.stream-name=entitymanagement-digimiddleware-events-stream-test-{{ .Values.regionID }}"
```

**Resources**:
```yaml
resources:
  requests:
    memory: "500Mi"
    cpu: "100m"
  limits:
    memory: "1000Mi"
    cpu: "200m"
```

### Digimiddleware

**Additional Fields Required**:
```yaml
syncServiceUrlEnding: "nicecxone-sov2.uk"  # Domain suffix for sync service
```

**Default Args**:
```yaml
args:
  - "--aws.region={{ .Values.awsRegion }}"
  - "--debug.addr=:9700"
  - "--http.addr=:8085"
  - "--kinesis.stream-name=entitymanagement-digital-events-stream-{{ .Values.regionID }}"
  - "--log.format=json"
  - "--persister.dynamo.digistate-table-name=entitymanagement-digi-state-{{ .Values.regionID }}"
  - "--persister.type=dynamo"
  - "--syncservice.baseuri={{ printf \"https://api-de-%s.%s/dfo/3.0\" .Values.areaID .Values.syncServiceUrlEnding }}"
  - "--mcr.accessdetails=$(MCR_ACCESS_DETAILS)"
  - "--digipro.addr=digi-digipro-{{ .Values.regionID }}.{{ .Release.Namespace }}.svc.cluster.local:8085"
  - "--log.level=debug"
```

**Resources (Higher memory for middleware)**:
```yaml
resources:
  requests:
    memory: "6676Mi"
    cpu: "1000m"
  limits:
    memory: "6676Mi"
    cpu: "1000m"
```

**High Availability**:
```yaml
replicaCount: 2
podDisruptionBudget:
  minAvailable: 1
```

### Digipro

**Additional Fields Required**:
```yaml
istioExcludeOutboundPorts: "1433"  # Exclude SQL Server port from Istio
twoLetterRegionID: "lo"  # Two-letter abbreviation for Kinesis Firehose compatibility
```

**Default Args (KCL-based event processing)**:
```yaml
args:
  - --aws.region={{ .Values.awsRegion }}
  - --clusterInfoPersister.dynamo.tenantclustermap-table-name=entitymanagement-digi-tenant-cluster-map-{{ .Values.regionID }}
  - --clusterInfoPersister.type=dynamo
  - --no-database.noop
  - --debug-addr=:9700
  - --http-addr=:8085
  - --kinesis.poller.stream-name=entitymanagement-digipro-events-stream-{{ .Values.regionID }}
  - --kcl.dynamodb.name={{ .Values.regionID }}-digi-digipro-checkpoint-kcl
  - --kcl.replicas={{ .Values.replicaCount }}
  - --kinesis.shard-count=1
  - --kcl.maxrecords=1000
  - --kcl.ReleaseTime=2025-09-24T21:00:00Z
  - --kcl.max-record-age-minutes=5
  - --log.format=json
  - --sqs.retry-queue-url=https://sqs.{{ .Values.awsRegion }}.amazonaws.com/{{ .Values.awsAccountID }}/{{ .Values.regionID }}-de-entitymanagement-digipro-continuation-queue
  - --sqs.dlq-url=https://sqs.{{ .Values.awsRegion }}.amazonaws.com/{{ .Values.awsAccountID }}/entitymanagement-digipro-DLQ-{{ .Values.regionID }}
  - --database.password=$(CLUSTER_DB_PW)
  - --database.user=$(CLUSTER_DB_UN)
  - --kinesis.stream-name-pattern=entitymanagement-{{ .Values.twoLetterRegionID }}-digi-{stream}-events-stream
```

**Resources (with ephemeral storage)**:
```yaml
resources:
  requests:
    memory: "500Mi"
    cpu: "100m"
    ephemeral-storage: "5Gi"
  limits:
    memory: "1000Mi"
    cpu: "200m"
    ephemeral-storage: "5Gi"

memoryResources:
  requests:
    memory: "500Mi"
    cpu: "100m"
  limits:
    memory: "1000Mi"
    cpu: "200m"
```

## Best Practices

### 1. Use Helm Templating

Always use `{{ .Values.regionID }}` and `{{ .Values.awsRegion }}` for dynamic values:

```yaml
# ✅ GOOD - Uses templating
- "--awsRegion={{ .Values.awsRegion }}"
- "--kinesis.stream-name=events-{{ .Values.regionID }}"

# ❌ BAD - Hardcoded values
- "--awsRegion=us-east-1"
- "--kinesis.stream-name=events-acva"
```

### 2. Base Configuration on Existing Files

Always start with a reference file from the same application:

```bash
# Copy and modify existing configuration
cp charts/digibeat/values-acva.yaml charts/digibeat/values-ukma.yaml
# Then update region-specific values
```

### 3. Verify Service Discovery URLs

Double-check that all internal service URLs follow the pattern:
- Include `{{ .Values.regionID }}` templating
- Use correct namespace (`{{ .Release.Namespace }}`)
- Use correct port numbers

### 4. Resource Limits

Start with conservative defaults:
```yaml
resources:
  requests:
    memory: "500Mi"
    cpu: "100m"
  limits:
    memory: "1000Mi"
    cpu: "200m"
```

Adjust based on actual usage after deployment.

### 5. Pod Disruption Budget

For new deployments, start with `minAvailable: 0` to allow flexibility:

```yaml
podDisruptionBudget:
  minAvailable: 0
```

Increase once the deployment is stable.

## Common Issues

### Issue: Helm Template Validation Fails

**Symptom**: `helm template` command fails with templating errors

**Solution**: Check that all Helm template syntax is correct:
- `{{ .Values.variableName }}` (not `${variableName}`)
- Proper YAML indentation
- No missing closing braces

### Issue: Service Discovery Not Working

**Symptom**: Application can't connect to other services

**Solution**: Verify:
- Service URLs use correct namespace: `{{ .Release.Namespace }}`
- Service URLs include regionID: `{{ .Values.regionID }}`
- Port numbers match the actual service ports

### Issue: Image Pull Errors

**Symptom**: Pods can't pull the Docker image

**Solution**: Verify:
- AWS Account ID matches the ECR repository
- AWS Region matches where ECR is located
- Image tag exists in ECR
- EKS nodes have permissions to pull from ECR

## Reference Pull Requests

Examples of DFI EKS deployment configurations in `acddevops-kubernetes-charts` repository:

**UK3 (u2lo) Region Deployment - March 2026:**
- [PR #78192](https://github.com/inContact/acddevops-kubernetes-charts/pull/78192) - digibeat config for u2lo
- [PR #78196](https://github.com/inContact/acddevops-kubernetes-charts/pull/78196) - digimiddleware config for u2lo
- [PR #78213](https://github.com/inContact/acddevops-kubernetes-charts/pull/78213) - digipro config for u2lo

**Pattern**: `charts/{application}/values-{regionID}.yaml`

**Key learnings from UK3 deployment:**
- ECR repository region **must always match** AWS region (eu-west-2 in this case)
- Digimiddleware requires `syncServiceUrlEnding` for UK Sovereign Cloud domains (nicecxone-sov2.uk)
- Digipro requires `twoLetterRegionID` for Kinesis Firehose compatibility (lo for u2lo)
- All three services happened to use v25.3.4 image tag, but **each application can have different tags**
- Initial mistake: Used wrong ECR regions (eu-west-1, ap-northeast-3) - corrected to eu-west-2
- Always ask for image tag for each application separately - don't assume they're the same

## Related Skills

- **infra-new-region-deployment**: Orchestrates full region deployment (this skill is part of that workflow)
- **infra-add-microservice-to-pipeline**: For adding new microservices to deployment pipeline
- **knowledge-base-research**: Search for deployment documentation and patterns

## Notes

- The `acddevops-kubernetes-workloads` repository contains the actual deployment automation that uses these values files
- Values files in `kubernetes-charts` are templates that get overridden during deployment
- Always include the comment: "These environmental values will be overridden with values from the acddevops-kubernetes-workloads repository"
