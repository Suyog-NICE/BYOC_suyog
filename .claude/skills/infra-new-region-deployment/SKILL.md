---
name: "New DFO Region Deployment"
description: "Orchestrates deployment of Digital First Omnichannel (DFO) to a new AWS region by tracking JIRA tickets and coordinating phases from Preparations through DevOps Verification"
when_to_use: "When deploying DFO platform to a new AWS region or creating a new environment. REQUIRES THREE INPUTS: (1) Confluence environment details page URL, (2) JIRA Deployment Epic ID, and (3) Confluence deployment checklist page URL with JIRA ticket references. This skill orchestrates the deployment workflow, tracks progress, and guides you through the phases."
allowed-tools: "*"
---

# New DFO Region Deployment Orchestrator

## Purpose

This skill orchestrates the deployment of the Digital First Omnichannel (DFO) platform to a new AWS region. It acts as a workflow orchestrator by:
- Fetching JIRA tickets from the deployment checklist
- Tracking progress across all deployment phases
- Guiding you through dependencies and blockers
- Updating STATUS.md with current state

**Source**: Based on [Confluence Template - New DFO environment/region deployment checklist](https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/576225539/TEMPLATE+-+New+DFO+environment+region+deployment+checklistl)

## When to Use This Skill

Use this skill when:
- Deploying DFO to a brand new AWS region (e.g., ZA1 PROD, AE1 PROD, UK3 PROD)
- Creating a new environment in an existing region
- Following the official DFO region deployment checklist
- Coordinating multi-phase deployment across DevOps, CNC, and Systems teams

## Required Inputs

**⚠️ CRITICAL**: This skill requires THREE inputs to begin:

### 1. Confluence Environment Details Page URL

**Format**: `https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/[PAGE_ID]/[Environment-Name]`

**Example**: `https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2727445955/UKSov2+United+Kingdom+UK3`

**Contains**: AWS Region, VPC CIDRs, Availability Zones, Domains, AWS Accounts, email configuration, etc.

### 2. JIRA Deployment Epic ID

**Format**: `DE-XXXXXX` or full Epic key

**Example**: `DE-148187` or `https://nice-ce-cxone-prod.atlassian.net/browse/DE-148187`

**Purpose**:
- Epic tracks the overall DFO deployment to the new region
- All deployment tasks are linked to this Epic
- Provides visibility to stakeholders on deployment progress

### 3. Confluence Deployment Checklist Page URL

**Format**: `https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/[PAGE_ID]/[Region]-deployment-checklist`

**Example**: `https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/3167256587/UKSOV2+UK3+-+New+DFO+environment+region+deployment+checklist`

**Contains**:
- JIRA ticket references for all deployment tasks
- Phase organization (Phase 0, 1, 2, 3)
- Dependencies between tasks
- Task ownership and status

**Purpose**: This is your source of truth for which JIRA tickets need to be worked on in which order.

## Workflow Overview

### Initial Setup (Steps 1-3)

**Step 1: Gather Required Inputs**

If not provided, ask the user for:
1. Confluence environment details page URL
2. JIRA Deployment Epic ID
3. Confluence deployment checklist page URL

**Step 2: Fetch Environment Configuration**

```bash
# Fetch environment details
mcp__atlassian__confluence_get_page
  page_id: "[Extract from URL]"
  include_metadata: true
  convert_to_markdown: true
```

**Extract key information**:
- CXone System (System ID): e.g., `uksov2`
- CXone Area (Area ID): e.g., `uk3`
- AWS Region: e.g., `eu-west-2`
- DFO VPC CIDR: e.g., `10.232.176.0/20`
- Core VPC CIDR: e.g., `10.232.152.0/21`
- EKS VPC CIDR: e.g., `10.232.160.0/20`
- Availability Zones: e.g., `euw2-az2, euw2-az3, euw2-az1`
- External Domain: e.g., `nicecxone-sov2.uk`
- Private Route53 Zone: e.g., `uksov2.internal`
- Email POC Domain: e.g., `mail-uk3.nicecxone-sov2.uk`

**Step 3: Fetch Deployment Checklist and Extract JIRA Tickets**

```bash
# Fetch deployment checklist page
mcp__atlassian__confluence_get_page
  page_id: "[Extract from checklist URL]"
  include_metadata: true
  convert_to_markdown: true
```

Parse the checklist to extract:
- **Phase 0 tickets**: Preparations (Security, IAM, T0 users)
- **Phase 1 tickets**: Infrastructure & Dependencies (VPC, DNS, Terraform, Ansible)
- **Phase 2 tickets**: Actual Deployment (Platform, Lambdas, Channels, EKS)
- **Phase 3 tickets**: DevOps Verification (Final checks, monitoring, handover)

For each JIRA ticket found:
- Extract ticket ID (e.g., `DE-123456`)
- Note the phase it belongs to
- Identify dependencies (blocking/blocked by)

**Step 4: Fetch JIRA Epic and Tickets**

```bash
# Fetch the Epic
mcp__atlassian__jira_get_issue
  issue_key: "[Epic ID from user]"
  fields: "*all"

# Fetch each ticket from the checklist
mcp__atlassian__jira_get_issue
  issue_key: "[Ticket ID]"
  fields: "summary,status,assignee,issuetype,description,labels"
```

**Step 5: Initialize STATUS.md**

Create STATUS.md to track deployment:

```markdown
# {REGION} DFO Deployment Status

**Region**: {REGION} (e.g., UK3, ZA1, AE1)
**System**: {SYSTEM_ID} (e.g., uksov2, ic, af)
**Started**: YYYY-MM-DD
**DevOps Lead**: @mention

## Links
- **Epic**: [DE-XXXXXX - {Epic Summary}](https://nice-ce-cxone-prod.atlassian.net/browse/DE-XXXXXX)
- **Environment Details**: [Confluence Page]({env_details_url})
- **Deployment Checklist**: [Confluence Page]({checklist_url})

## Environment Configuration (from Confluence)

**CXone System**: {system_id}
**CXone Area**: {area_id} ({REGION})
**AWS Region**: {aws_region}

### Network
- DFO VPC CIDR: {dfo_vpc_cidr}
- Core VPC CIDR: {core_vpc_cidr}
- EKS VPC CIDR: {eks_vpc_cidr}
- Availability Zones: {azs}

### Domains
- External: {external_domain}
- Internal Route53: {internal_route53}
- Email POC: {email_poc_domain}

## Deployment Progress

### Phase 0 - Preparations
- [ ] {Task summary} - [{JIRA-ID}] - Status: {status}
- [ ] {Task summary} - [{JIRA-ID}] - Status: {status}
...

### Phase 1 - Infrastructure & Dependencies
- [ ] {Task summary} - [{JIRA-ID}] - Status: {status}
...

### Phase 2 - Actual Deployment
- [ ] {Task summary} - [{JIRA-ID}] - Status: {status}
...

### Phase 3 - DevOps Verification
- [ ] {Task summary} - [{JIRA-ID}] - Status: {status}
...

## Current Work

**Next Task**: [{JIRA-ID}] {Task summary}
- Status: {status}
- Blockers: {list any blocking tickets}
- Owner: {assignee}

## Blockers & Issues

{List any tickets that are blocked or have issues}

## Notes

{Any important notes or decisions}
```

---

## Deployment Phases

### Phase 0 - Preparations

**Purpose**: Set up security tokens, IAM roles, pre-checks, and T0 users before any infrastructure deployment.

**Key Task Categories**:
- Security tokens (OAuth, JWT secrets)
- DevOps tasks (service availability checks, external configs, AMI/ECR replication)
- IAM service access roles (DFO and DFI)
- Pre-checks configuration
- T0 user requests (DFO Platform, Channels, DFI services, DFW)

**Important**: All T0 user requests must be tracked in S&C Earth Teams channel.

### Phase 1 - Infrastructure & Dependencies

**Purpose**: Deploy VPC, set up peering, DNS, and prepare the infrastructure base.

**Key Task Categories**:
- DevOps tasks (Terraform stack, Ansible stack, infrastructure base, ECR replication)
- CNC tasks (PrivateLink, MSK access)
- Systems/Network tasks (VPC peering, DNS assignment)

**Important**: VPC must be deployed before CNC and Systems tickets can be created.

### Phase 2 - Actual Deployment

**Purpose**: Deploy all DFO, DFI, DFW components.

**Key Task Categories**:
- Core Infrastructure (Terraform stack, logging platform, Jenkins jobs)
- Platform deployment (Platform Backend, Agent Console, Lambdas)
- Platform Kafka topics
- Lambda deployments (DFO, Integration, DFI, DFW)
- DFI EKS services (Digibeat, Digimiddleware, Digipro)
- Channel Integrations and microservices
- Web Modules
- Email SES configuration
- Monitoring setup

### Phase 3 - DevOps Verification Before Handover

**Purpose**: Final verification and readiness checks before handing over to testing teams.

**Key Task Categories**:
- Final deployment verification (Pre-Check suite, CloudFront, DF Channels config)
- E2E test setup
- Offsite monitoring
- Handover to development teams (Platform, Channels, Chat, Mobile SDK, DFI, DFW)

---

## Orchestration Workflow

### Daily Workflow

**1. Update Status from JIRA**

```bash
# For each ticket in STATUS.md, fetch current status
mcp__atlassian__jira_get_issue
  issue_key: "[Ticket ID]"
  fields: "summary,status,assignee"
```

Update STATUS.md with current status of all tickets.

**2. Identify Next Tasks**

- Find tickets that are "To Do" or "Ready for Work"
- Check if dependencies are met (no blocking tickets in progress)
- Identify tickets that can be worked in parallel
- Flag any blockers or issues

**3. Work on a Task**

When working on a specific JIRA ticket:

1. **Fetch ticket details**:
   ```bash
   mcp__atlassian__jira_get_issue
     issue_key: "[Ticket ID]"
     fields: "*all"
   ```

2. **Review ticket description** for:
   - Definition of Done (DoD)
   - Technical details
   - Dependencies
   - Configuration requirements

3. **Execute the work** according to the ticket

4. **Update JIRA ticket**:
   ```bash
   mcp__atlassian__jira_add_comment
     issue_key: "[Ticket ID]"
     comment: "Work completed: [describe what was done]"

   mcp__atlassian__jira_update_issue
     issue_key: "[Ticket ID]"
     fields: {"status": "Done"}
   ```

5. **Update STATUS.md** to reflect completion

**4. Handle Blockers**

When a ticket is blocked:
- Document the blocker in STATUS.md
- Add a comment to the JIRA ticket
- Follow up with responsible team (CNC, Systems, S&C Earth)
- Move to next available task

---

## Key Integration Points

### CNC (Cloud Network Connectivity) Tasks

- **PrivateLink**: Required after DFO VPC is deployed
- **MSK Access**: Required for Platform Kafka integration
- Track tickets in CNC JIRA project
- May require manual ticket creation if automation fails

### Systems and Network Tasks

- **VPC Peering + Routes**: Create SNOW ticket after VPC deployed
- **DNS Assignment**: Request via SNOW Service Catalog
- Coordinate with Arif Jan Ashraf, Hrishikesh Pachlag, Jon Swick

### S&C Earth (T0 Users)

- Track all T0 user requests in S&C Earth Teams channel
- **CRITICAL**: T0 keys expire after 1 week of inactivity
- Request both credentials AND testing tenant ID for Service Token Lambda

### Team Handovers

After Phase 3 DevOps verification:
- DFO Platform team
- Ostrava team (remaining Channels)
- Chat team
- Mobile SDK team
- DFI team
- DFW team

---

## Common Patterns

### Working with External Teams

**Pattern**: Create external request → Track in STATUS.md → Follow up

Example for CNC PrivateLink:
1. Fetch VPC ID from Terraform output (Task 12)
2. Create CNC ticket with VPC details
3. Add ticket link to STATUS.md blockers
4. Follow up every 2-3 days
5. Mark unblocked when CNC ticket resolved

### Handling Dependencies

**Pattern**: Check dependencies → Work on parallel tasks → Resume when unblocked

Example:
- Task 14 (PrivateLink) depends on Task 12 (Deploy VPC)
- While waiting: Work on Task 13 (ECR replication)
- After VPC deployed: Create PrivateLink ticket

### Configuration Management

**Pattern**: Generate config → Get team approval → Deploy

Example for Platform Backend:
1. Generate passwords, tokens, keys
2. Create PR with configuration
3. Request approval from Platform team
4. Deploy via Ansible/Jenkins after approval

---

## Troubleshooting

### JIRA Ticket Not Found

If a ticket from checklist doesn't exist:
1. Check if ticket is in a different Epic
2. Verify ticket ID is correct
3. Create ticket if missing (link to Epic)
4. Update checklist page

### Confluence Page Parse Issues

If checklist page structure is unexpected:
1. Review page manually to identify JIRA ticket references
2. Extract tickets using pattern matching (DE-XXXXXX)
3. Document any missing or malformed ticket references

### Task Dependencies Unclear

If blocking relationships are unclear:
1. Review JIRA ticket descriptions
2. Check Confluence template for guidance
3. Ask user or team lead for clarification
4. Document decision in STATUS.md

---

## Best Practices

1. **Update STATUS.md frequently** - After each task completion or significant progress
2. **Track external requests** - SNOW, CNC, S&C tickets can become critical blockers
3. **Work in parallel** - Identify tasks that can run concurrently
4. **Document VPC details early** - Many requests need VPC ID, CIDR, subnet IDs
5. **Keep T0 users active** - Keys expire after 1 week of inactivity
6. **Validate PRs with teams** - Configuration changes need team approval
7. **Test incrementally** - Don't wait until the end to verify functionality
8. **Follow up on blockers** - External teams need regular reminders
9. **Communicate progress** - Update JIRA comments for visibility
10. **Coordinate handovers** - Ensure teams are ready to receive the deployment

---

## Reference Documentation

### Critical Pages
- [Confluence: New Region Deployment Template](https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/576225539)
- [Developers Manifest: Environment Deployment](https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/environment-deployment.md)

### Infrastructure Repositories
- [GitHub: PreCheck-Automation-Scripts](https://github.com/nice-cxone/PreCheck-Automation-Scripts)
- [GitHub: cicd-iam-service-roles](https://github.com/inContact/cicd-iam-service-roles)
- [GitHub: acddevops-kubernetes-charts](https://github.com/inContact/acddevops-kubernetes-charts)
- [GitHub: infra-terraform](https://github.com/inContact/infrastructure-live)
- [GitHub: infra-ansible](https://github.com/BrandEmbassy/infra-ansible)

---

## Skill Maintenance

**Last Updated**: 2025-01-12
**Maintained By**: Digital Prague DevOps
**Version**: 2.0 (Orchestrator mode)
