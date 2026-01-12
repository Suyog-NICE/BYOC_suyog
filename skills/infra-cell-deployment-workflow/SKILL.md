---
name: "Complete Cell Creation and Deployment Workflow"
description: "End-to-end orchestration guide for creating, configuring, and deploying a new cell across multiple infrastructure repositories"
when_to_use: "When you need to create and deploy a new cell to an environment. This is the PRIMARY orchestration skill for cell deployment, coordinating work across infra-terraform, infra-ansible, and infra-ci repositories."
allowed-tools: "Bash(git:*), AskUserQuestion, Read"
---

# Complete Cell Creation and Deployment Workflow

## ⚠️ This is the PRIMARY orchestration skill for cell deployment

Use this skill when you need to coordinate cell deployment across multiple repositories. This workflow orchestrates the complete process and references repository-specific skills for detailed implementation.

**Repository-Specific Skills**:
- **infra-terraform**: `repos/infra-terraform/.claude/skills/cell-deployment/` - Terraform resource generation and state management
- **infra-ansible**: `repos/infra-ansible/.claude/skills/cell-deployment/` - Ansible configuration
- **infra-ci**: `repos/infra-ci/.claude/skills/cell-deployment/` - Jenkins job configuration

## What is a Cell?

A cell is a complete set of infrastructure resources that provides an isolated compute and data layer for the platform. Each cell includes:
- **ECS Cluster** - Container orchestration for running services
- **Load Balancers** - ALB and NLB for traffic distribution
- **ElastiCache Clusters** - Redis caching for platform, eventhub, visitors, and tracked data
- **API Gateways** - Entry points for EventHub API traffic
- **CloudFront Distributions** - CDN for EventHub content delivery
- **Kinesis Streams** - Data streaming infrastructure
- **OpenSearch Cluster** - Search and analytics engine

Cells enable horizontal scaling by allowing the platform to distribute load across multiple isolated resource sets.

## Prerequisites

### Required Information
1. **Cell ID**: 3-digit numeric string (e.g., `001`, `002`, `003`)
2. **Target Environment**: Full path to environment (e.g., `env/ic/na1/prod`)
3. **Resource Sizing**: Decisions on instance types and shard counts (or use defaults)

### Required Access
- Write access to all three repositories: `infra-terraform`, `infra-ansible`, `infra-ci`
- Python 3 with venv support
- Copier installed (`pip install copier`)
- Git configured with appropriate credentials

### Working Directory Requirements
You will work in multiple repository directories during this workflow. The orchestrator will guide you to the correct directory for each phase.

## Complete Workflow Overview

**IMPORTANT**: This is a two-phase workflow where ALL pull requests are prepared first, then deployed in strict order.

```
Phase 1: Prepare All Pull Requests (Do This First!)
├── Part A: infra-terraform PR #1 (Core Infrastructure)
│   └── Use skill: repos/infra-terraform/.claude/skills/cell-deployment/
├── Part B: infra-ansible PR
│   └── Use skill: repos/infra-ansible/.claude/skills/cell-deployment/
├── Part C: infra-ci PR
│   └── Use skill: repos/infra-ci/.claude/skills/cell-deployment/
├── Part D: infra-terraform PR #3 (Update Default CloudFront)
│   └── Use skill: repos/infra-terraform/.claude/skills/cell-deployment/
└── Part E: infra-terraform PR #2 (API Gateway & CloudFront)
    └── Use skill: repos/infra-terraform/.claude/skills/cell-deployment/

Phase 2: Deployment & Merge Workflow (Strict Order Required)
├── 1. Merge and deploy infra-terraform PR #1
├── 2. Merge infra-ansible PR
├── 3. Merge infra-ci PR
├── 4. Deploy Platform Backend for cell
├── 5. Deploy EventHub for cell
├── 6. Deploy monitoring agents
├── 7. Run Prometheus deployment job
├── 8. Remove cell DNS from default CloudFront state
├── 9. Merge infra-terraform PR #3
├── 10. Import cell DNS into new CloudFront state
└── 11. Merge infra-terraform PR #2
```

**Key Points**:
- **ALL PRs are created upfront** before any deployment begins
- PRs can be reviewed in parallel
- Merging and deployment must follow the strict order shown in Phase 2
- infra-terraform has 3 separate PRs that merge at different times

## Phase 1: Prepare All Pull Requests

This phase creates ALL pull requests across all repositories before any deployment begins.

### Part A: infra-terraform PR #1 (Core Infrastructure)

**Navigate to**: `repos/infra-terraform/` or your task's infra-terraform worktree

**Use skill**: `repos/infra-terraform/.claude/skills/cell-deployment/SKILL.md`

**Follow**: Section "Part A: Create PR #1 (Core Infrastructure)"

**Creates**:
- ECS Cluster, Load Balancers, ElastiCache, Kinesis, OpenSearch
- Excludes API Gateway and CloudFront (they depend on EventHub being deployed)

### Part B: infra-ansible PR

**Navigate to**: `repos/infra-ansible/` or your task's infra-ansible worktree

**Use skill**: `repos/infra-ansible/.claude/skills/cell-deployment/SKILL.md`

**Follow**: The complete ansible skill guide

**Creates**:
- Cell-specific ansible configuration
- Prometheus ECS discovery updates
- Platform-backend cell configuration
- Cell count variable update

### Part C: infra-ci PR

**Navigate to**: `repos/infra-ci/` or your task's infra-ci worktree

**Use skill**: `repos/infra-ci/.claude/skills/cell-deployment/SKILL.md`

**Follow**: The complete CI skill guide

**Creates**:
- Jenkins deployment jobs for the new cell
- Updates getCellIds function

### Part D: infra-terraform PR #3 (Update Default CloudFront)

**Navigate to**: `repos/infra-terraform/` or your task's infra-terraform worktree

**Use skill**: `repos/infra-terraform/.claude/skills/cell-deployment/SKILL.md`

**Follow**: Section "Part D: Create PR #3 (Update Default CloudFront)"

**Creates**:
- Update to default EventHub CloudFront to exclude new cell
- Prevents domain conflicts

### Part E: infra-terraform PR #2 (API Gateway & CloudFront)

**Navigate to**: `repos/infra-terraform/` or your task's infra-terraform worktree

**Use skill**: `repos/infra-terraform/.claude/skills/cell-deployment/SKILL.md`

**Follow**: Section "Part E: Create PR #2 (API Gateway & CloudFront)"

**Creates**:
- Cell-specific API Gateway and CloudFront
- Will be merged AFTER EventHub is deployed

---

**✅ Phase 1 Complete**: All 5 PRs created and ready for parallel review!

**PRs Created**:
1. ✅ infra-terraform PR #1 - Core infrastructure
2. ✅ infra-ansible PR - Ansible configuration
3. ✅ infra-ci PR - Jenkins jobs
4. ✅ infra-terraform PR #3 - Default CloudFront update
5. ✅ infra-terraform PR #2 - API Gateway & CloudFront

---

## Phase 2: Deployment & Merge Workflow

This phase executes the deployment in strict order. All PRs should already be approved.

**Navigate to**: `repos/infra-terraform/` or your task's infra-terraform worktree

**Use skill**: `repos/infra-terraform/.claude/skills/cell-deployment/SKILL.md`

**Follow**: Section "Phase 2: Deployment & Merge Workflow"

This section includes:
1. Merging PR #1 and monitoring deployment
2. Merging ansible and CI PRs
3. Deploying Platform Backend and EventHub
4. Deploying monitoring
5. DNS state management (critical!)
6. Merging PRs #3 and #2 in correct order

**CRITICAL STEPS**:
- Step 8: Remove cell DNS from default CloudFront state (before merging PR #3)
- Step 10: Import cell DNS into new CloudFront state (before merging PR #2)

These state management steps prevent DNS record conflicts and deployment failures.

## Post-Deployment Verification

**Use skill**: `repos/infra-terraform/.claude/skills/cell-deployment/SKILL.md`

**Follow**: Section "Post-Deployment Verification"

Verify:
- Cell resources are created
- Services are deployed and running
- Monitoring is operational
- Cell functionality works end-to-end

## Troubleshooting

If you encounter issues:

1. **Repository-specific problems**: Refer to the repository's cell-deployment skill
2. **Cross-repository coordination**: Use this orchestrator skill
3. **State management issues**: See infra-terraform skill, "State File Management" section

## Important Notes

### DO NOT Include in First PR
- API Gateway and CloudFront resources depend on EventHub being deployed
- They are created in a separate PR (PR #2) that merges after EventHub deployment

### State Management is Critical
- DNS records must be properly transitioned between CloudFront distributions
- Follow the exact state removal and import steps in Phase 2
- Skipping these steps will cause deployment failures

### All PRs Before Any Deployment
- Create ALL 5 pull requests before starting Phase 2
- This enables parallel review and ensures readiness
- Do not merge PRs until all are approved and ready

## Reference

### Repository-Specific Skills
- **infra-terraform**: `repos/infra-terraform/.claude/skills/cell-deployment/SKILL.md`
- **infra-ansible**: `repos/infra-ansible/.claude/skills/cell-deployment/SKILL.md`
- **infra-ci**: `repos/infra-ci/.claude/skills/cell-deployment/SKILL.md`

### Related Documentation
- [infra-terraform README](../../repos/infra-terraform/README.md)
- [infra-ansible README](../../repos/infra-ansible/README.md)
- [infra-ci README](../../repos/infra-ci/README.md)

### Related Skills
- `infra-terraform-create-prs` - Creating infrastructure PRs with proper workflow
