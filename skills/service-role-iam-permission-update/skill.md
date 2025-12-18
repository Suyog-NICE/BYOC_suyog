---
name: "Service Role IAM Permission Update"
description: "Add AWS IAM permissions to service roles in legacy and IC environments via infra-iam-service-roles and cicd-iam-service-roles repositories"
when_to_use: "When a service (platform, channel-integrations, etc.) needs new AWS permissions for SQS, S3, Kinesis, or other AWS services"
allowed-tools: "Bash, Read, Edit, Write, Glob, Grep, mcp__github__create_pull_request, mcp__github__add_issue_comment"
---

# Service Role IAM Permission Update

## Purpose

Update AWS IAM permissions for Digital Engagement services (platform, channel-integrations, etc.) across legacy and IC environments by modifying IAM policy documents in two infrastructure repositories.

## When to Use This Skill

Use this skill when:
- A service needs new AWS permissions (e.g., `sqs:GetQueueAttributes`, `s3:PutObject`)
- Backend code requires additional AWS API access
- Implementing features that interact with new AWS services
- Error logs show AWS permission denied errors

## Repository Overview

### 1. infra-iam-service-roles (Legacy Environments)

**Repository**: `BrandEmbassy/infra-iam-service-roles`
**Environments**: Legacy and lower IC environments
**Branching**: Standard git flow from `master`
**Deployment**: Traditional deployment process

### 2. cicd-iam-service-roles (IC Environments)

**Repository**: `inContact/cicd-iam-service-roles`
**Environments**: IC production environments
**Branching**: ⚠️ **CRITICAL** - ALWAYS start from and target `pre-prod-digital-engagement`
**Deployment**: Via Spacelift at https://incontact.app.spacelift.io/stacks?query=digital-engagement

## Core Workflow

### Step 1: Identify the Service and Permission

Determine:
- **Service name**: platform, channel-integrations, etc.
- **Permission needed**: Specific AWS action (e.g., `sqs:GetQueueAttributes`)
- **Resource pattern**: ARN pattern or wildcard

Example: Platform service needs `sqs:GetQueueAttributes` for monitoring queues

### Step 2: Update infra-iam-service-roles (Legacy)

1. **Create branch** from `master`:
```bash
cd repos/infra-iam-service-roles
git fetch --all
git checkout -b DE-XXXXX-add-permission-description
```

2. **Find the policy document**:
```bash
grep -n 'data "aws_iam_policy_document" "platform"' modules/be_iam_definitions/iam_policies.tf
```

3. **Add permission** to appropriate statement:
   - Locate the relevant statement block (SQS, S3, Kinesis, etc.)
   - Add permission in alphabetical order within the actions list
   - Verify resource patterns match

4. **Commit and push**:
```bash
git add modules/be_iam_definitions/iam_policies.tf
git commit -m "DE-XXXXX Add [permission] for [service] service"
git push -u origin DE-XXXXX-add-permission-description
```

5. **Create PR** targeting `master`:
```bash
gh pr create --title "DE-XXXXX Add [permission] for [service]" --body "Description..."
```

### Step 3: Update cicd-iam-service-roles (IC)

⚠️ **CRITICAL BRANCHING REQUIREMENT**

1. **ALWAYS start from `pre-prod-digital-engagement`**:
```bash
cd repos/cicd-iam-service-roles
git fetch --all
git checkout pre-prod-digital-engagement
git pull origin pre-prod-digital-engagement
git checkout -b DE-XXXXX-add-permission-description
```

2. **Find the policy document**:
```bash
grep -n 'data "aws_iam_policy_document" "platform"' digital-engagement/policies.tf
```

3. **Add permission** (same as Step 2.3)

4. **Commit and push**:
```bash
git add digital-engagement/policies.tf
git commit -m "DE-XXXXX Add [permission] for [service] service"
git push -u origin DE-XXXXX-add-permission-description
```

5. **Create PR targeting `pre-prod-digital-engagement`**:
```bash
gh pr create --base pre-prod-digital-engagement --title "DE-XXXXX Add [permission] for [service]" --body "Description..."
```

### Step 4: Coordinate with DX DevOps

**IMPORTANT**: Both repositories require DX DevOps involvement

1. **Request code review** from DX DevOps team
2. **Coordinate deployment** timing with DevOps
3. **Deployment for IC environments** happens via Spacelift: https://incontact.app.spacelift.io/stacks?query=digital-engagement

## Common Service Policy Locations

| Service | infra-iam-service-roles | cicd-iam-service-roles |
|---------|------------------------|------------------------|
| platform | `modules/be_iam_definitions/iam_policies.tf` | `digital-engagement/policies.tf` |
| channel-integrations | `modules/be_iam_definitions/iam_policies.tf` | `digital-engagement/policies.tf` |

Search pattern:
```bash
grep -n 'data "aws_iam_policy_document" "[service-name]"' [file-path]
```

## Best Practices

### Permission Scoping
- ✅ Use specific actions (e.g., `sqs:GetQueueAttributes` not `sqs:*`)
- ✅ Maintain alphabetical order in action lists
- ✅ Match existing resource patterns
- ✅ Add only necessary permissions

### Commit Messages
- Include JIRA ticket: `DE-XXXXX Add permission description`
- Explain why: "Enable queue monitoring dashboard"
- Mention affected service: "for platform service"

### PR Descriptions
Include:
- **Description**: One-line summary
- **Possible impact**: IAM permissions, affected services
- **Context**: Why this permission is needed
- **Deployment notes**: Coordination requirements

## Reference Pull Requests

Examples of IAM permission updates:
- [infra-iam-service-roles #182](https://github.com/BrandEmbassy/infra-iam-service-roles/pull/182) - Added sqs:GetQueueAttributes for platform
- [cicd-iam-service-roles #4874](https://github.com/inContact/cicd-iam-service-roles/pull/4874) - Added sqs:GetQueueAttributes for platform (targeting pre-prod-digital-engagement)

## Common Pitfalls

❌ **Wrong base branch in cicd-iam-service-roles**
- ALWAYS use `pre-prod-digital-engagement`, never `master` or `main`

❌ **Forgetting to update both repositories**
- Legacy environments won't get the permission
- IC environments won't get the permission

❌ **Not coordinating with DevOps**
- Deployments must be coordinated
- Code reviews are required

❌ **Overly broad permissions**
- Use specific actions, not wildcards when possible
- Follow principle of least privilege

## Deployment Timeline

1. **Create PRs** in both repositories
2. **Code review** by DX DevOps (usually 1-2 days)
3. **Deployment coordination** with DevOps team
4. **Legacy deployment** via traditional process
5. **IC deployment** via Spacelift (DevOps orchestrates)
6. **Verification** by DevOps that permissions are active
