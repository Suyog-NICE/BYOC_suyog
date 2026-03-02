---
name: "JIRA: DevOps Refinement Analysis"
description: "Analyze JIRA tickets for devops refinement meetings, providing implementation summary, acceptance criteria, story point estimation, and subtask breakdown with actual repository impact analysis. Automatically updates JIRA with refinement outcomes."
when_to_use: "When analyzing JIRA tickets during devops refinement meetings to estimate complexity and plan implementation"
allowed-tools: "mcp__atlassian__jira_get_issue, mcp__atlassian__jira_update_issue, mcp__atlassian__jira_add_comment, mcp__atlassian__jira_search, mcp__atlassian__confluence_search, mcp__atlassian__confluence_get_page, AskUserQuestion, Glob, Grep, Read"
---

# JIRA DevOps Refinement Analysis

This skill analyzes JIRA tickets to provide concise refinement summaries for devops meetings and **automatically updates JIRA** with the refinement outcomes.

## Input Required

- **JIRA Ticket Number**: The ticket key (e.g., DE-12345) to analyze

## JIRA Board Location

DevOps tickets are managed on the DE board:
- **Board URL**: https://nice-ce-cxone-prod.atlassian.net/jira/software/c/projects/DE/boards/173
- **Board name** DE Prague Ops Board
- **Project Key**: DE

## Automatic JIRA Updates

**IMPORTANT**: This skill automatically updates JIRA tickets after completing the refinement analysis. When you finish the analysis, you MUST update the ticket with:

1. **Acceptance Criteria** - Set `customfield_10039` with the generated criteria as plain text
2. **Label** - Add "refinement-ready" label
3. **Implementation Comment** - Add detailed refinement analysis including **suggested story points**

**DO NOT set story points automatically** - Story points (`customfield_10016`) should be set by the team during refinement discussions, not by this skill. Include the suggested points in the comment instead.

**Never skip the JIRA update** - refinement is not complete until the ticket is updated.

## Analysis Output Format

Provide a concise refinement summary with the following sections:

### 1. Implementation Summary
Brief overview in 1-2 sentences: what needs to be done and why.

### 2. Repository Impact (if applicable)
Identify which repositories in `repos/` are affected:
- **Repository Name**: What needs to change (files to create/modify)
- Only include if you've verified the repository exists and identified specific impact

### 3. Key Implementation Steps
High-level steps (3-6 bullet points):
- Step 1: [What needs to be done]
- Step 2: [What needs to be done]
- Step 3: [What needs to be done]

### 4. Acceptance Criteria
Clear, testable criteria that define "done" (3-8 items):
- [ ] Criterion 1: [Specific, measurable outcome]
- [ ] Criterion 2: [Specific, measurable outcome]
- [ ] Criterion 3: [Specific, measurable outcome]

**Format Guidelines for Acceptance Criteria:**
- Use action verbs (implemented, configured, verified, tested)
- Be specific and measurable
- Focus on business value and technical outcomes
- Include testing/validation requirements
- Keep each criterion atomic (one clear outcome per item)

### 5. Story Point Estimation

**Suggested Story Points: [1|2|3]**

**IMPORTANT**: Always use "Suggested Story Points" (not just "Story Points") to emphasize that this is a recommendation for the team, not a mandate.

**Quick Reasoning** (2-3 bullet points):
- Complexity factor
- Risk/uncertainty factor
- Time estimate

**Story Point Scale:**
- **1 point**: Simple, clear requirements, <1 day
- **2 points**: Moderate complexity, some unknowns, 1-2 days
- **3 points**: High complexity, many unknowns, 3-5 days

**IMPORTANT - Multi-Environment Deployments:**
- **DO NOT increase story points** just because a change needs to be deployed to multiple environments
- Deploying to 5 environments vs 20 environments is a **process/rollout concern**, not a complexity concern
- The technical work is the same regardless of how many environments exist
- Story points should reflect the **complexity of the change itself**, not the number of places it will be deployed
- If a change is simple (1 point) in one environment, it remains 1 point even if deployed to 23 environments
- Time for phased rollouts is accounted for in sprint planning and release management, not story points

**Example:**
- ❌ WRONG: "Removing Kinesis stream from 23 environments = 3 points because of volume"
- ✅ CORRECT: "Removing Kinesis stream = 1 point (simple terragrunt destroy), deployed across 23 environments following standard rollout process"

### 6. Subtask Breakdown (for 3-point stories only)

**Suggested Subtasks:**
1. **[Subtask Name]** (1-2 points) - [Brief deliverable]
2. **[Subtask Name]** (1-2 points) - [Brief deliverable]
3. **[Subtask Name]** (1 point) - [Brief deliverable]

## Analysis Process

### Step 1: Retrieve Ticket
Use `mcp__atlassian__jira_get_issue` to fetch the ticket details.

### Step 2: Explore Repository Impact (CRITICAL)

**For infrastructure/deployment tickets**, explore `repos/` to understand actual impact:

```bash
# List available repositories
ls -la repos/

# Search for relevant files/modules
find repos/<repo-name> -name "*<keyword>*" -type f | head -20

# Search for configuration patterns
grep -r "<keyword>" repos/<repo-name>/ --include="*.tf" --include="*.hcl" --include="*.yml"

# Check existing structure
ls -la repos/<repo-name>/modules/<module-name>/
ls -la repos/<repo-name>/env/<env>/<component>/
```

**When to explore:**
- Infrastructure changes (Terraform, Ansible, CI/CD)
- Deployments or configuration changes
- Module updates or new components
- Multi-repository changes

**What to identify:**
- Which repos are affected (infra-terraform, infra-ansible, infra-ci, docker, etc.)
- Existing files/modules/configurations related to the ticket
- Files that need creation vs modification
- Environment-specific configurations
- Dependencies between repositories

**Skip exploration for:**
- Simple configuration changes with known locations
- Tickets with explicit file paths already documented
- Pure process/documentation tickets

### Step 3: Analyze Requirements
Identify scope, complexity, unknowns based on ticket and repository exploration.

### Step 4: Identify Approaches
Consider multiple solutions if applicable, based on actual codebase patterns found.

### Step 5: Generate Output
Follow the format above, including repository impact from your exploration.

### Step 6: Update JIRA Ticket (REQUIRED)

After generating the refinement analysis, **immediately update the JIRA ticket**:

**Update Issue Fields:**
```
mcp__atlassian__jira_update_issue(
    issue_key="DE-XXXXX",
    fields={
        "customfield_10039": "<acceptance_criteria_text>",  # Plain text with bullets/checkboxes
        "labels": ["refinement-ready"]
    }
)
```

**IMPORTANT**:
- Do NOT include `customfield_10016` (story points) in the update. Story points should be set by the team during refinement meetings.
- Only add "refinement-ready" label - do not add additional labels like "refined", "sprint-ready", or technology-specific tags

**Add Implementation Comment:**
```
mcp__atlassian__jira_add_comment(
    issue_key="DE-XXXXX",
    comment="<detailed_refinement_analysis>"
)
```

**Acceptance Criteria Format** (for customfield_10039):
- Use plain text with checkboxes: `- [ ] Criterion text`
- Include 3-8 specific, testable criteria
- Be clear and measurable
- Example:
  ```
  - [ ] CloudWatch metrics verified showing zero traffic
  - [ ] Resources destroyed in all environments
  - [ ] Terraform state cleaned up
  - [ ] AWS Console verification complete
  ```

**Label Guidelines:**
- Add only: `refinement-ready`
- Do NOT add any other labels (environment, technology, or component labels should be added manually by the team if needed)

**Comment Format:**
Include in the JIRA comment:
- Implementation summary
- Repository impact (which repos, which files)
- Recommended implementation approach
- **Suggested story points with reasoning** (team will set the actual value)
- Any warnings or important notes

**Verification:**
After updating, confirm:
- Acceptance criteria are populated (customfield_10039)
- "refinement-ready" label is applied (and ONLY this label)
- Comment is visible with suggested story points
- Story points field (customfield_10016) remains UNCHANGED

## Key Principles

- **Be concise**: Focus on actionable information only
- **Highlight uncertainty**: Call out unknowns that affect estimation
- **Provide context**: Consider team expertise and codebase familiarity
- **Split wisely**: Only break down 3-point stories into subtasks
- **Use "Suggested"**: Always refer to story points as "Suggested Story Points" to emphasize they are recommendations for team discussion
- **Estimate complexity, not volume**: Multi-environment deployments don't increase story points - focus on technical complexity of the change itself, not how many places it's deployed
- **Always update JIRA**: Refinement is not complete until the ticket is updated with acceptance criteria and "refinement-ready" label

## Example Output

```
# Refinement: DE-12345 - Migrate to JWT Authentication

## Implementation Summary
Replace legacy authentication middleware with JWT-based system across all API endpoints and client applications.

## Key Implementation Steps
- Add JWT middleware alongside existing auth system
- Update API endpoints to support both auth methods
- Migrate frontend applications incrementally
- Monitor dual-system operation for 1 week
- Remove legacy middleware and cleanup

## Acceptance Criteria
- [ ] JWT middleware implemented and deployed to all services
- [ ] API endpoints accept both legacy and JWT tokens
- [ ] All frontend applications migrated to use JWT tokens
- [ ] Authentication successful for 100% of test users
- [ ] Monitoring shows no auth failures for 1 week
- [ ] Legacy middleware removed from codebase
- [ ] Documentation updated with new auth flow
- [ ] Security review passed

## Story Point Estimation

**Suggested Story Points: 3**

**Quick Reasoning:**
- High complexity: Security-critical, multiple services affected
- Moderate uncertainty: Frontend coordination timing unclear
- Estimated 4-5 days including testing and migration

## Subtask Breakdown

**Suggested Subtasks:**
1. **Backend JWT Support** (2 points) - Dual auth support in all services
2. **Frontend Migration** (1 point) - Client apps using JWT
3. **Cleanup & Documentation** (1 point) - Remove legacy code
```

## Common Pitfalls

- Don't underestimate uncertainty - round up if unsure
- Don't over-analyze - refinement isn't detailed design
- Don't ignore team context and codebase familiarity
- Don't forget cross-team dependencies
- Don't inflate story points for multi-environment deployments - volume of environments ≠ complexity
- Don't skip updating JIRA - refinement analysis without ticket update is incomplete work

## Insufficient Information Handling

If ticket lacks clarity:
- List what's missing
- Increase estimate due to uncertainty
- Suggest specific clarifying questions
