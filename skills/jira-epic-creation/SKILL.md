---
name: "JIRA: Create Epic"
description: "Create a new JIRA Epic with proper structure, fields, and acceptance criteria for the Digital team"
when_to_use: "When user requests creating a new JIRA epic for a large body of work spanning multiple stories"
allowed-tools: "mcp__atlassian__jira_create_issue, mcp__atlassian__jira_update_issue, mcp__atlassian__jira_get_issue, AskUserQuestion"
---

# Create Epic in JIRA

**⚠️ Epic vs Story**: Use this skill for creating Epics (large bodies of work). For individual stories, use the `jira-story-creation` skill instead.

When creating an Epic in JIRA, please ensure the ticket includes the following sections and details to facilitate clear understanding and planning of the large body of work.

Write a summary before actually executing the creation of the epic and ask user for confirmation. In the summary, each field should be on its own line.

## JIRA Fields

- **JIRA Project Name** CX_Digital_Engagement
- **JIRA Project Key** DE
- **JIRA Type** Epic
- **JIRA Team Name** - **ASK USER** which team should own this epic (e.g., DF-Sandy, Digital Prague, etc.)
- **JIRA Components** DX Platform (or ask user if different)
- **JIRA Priority** P1 | P2 | P3 | P4 (usually use P2 or P3 for epics)
- **JIRA Story Points (customfield_10038)** 1 | 2 | 3 | 5 (epics typically 3-5 representing larger effort)
- **JIRA Product Area (customfield_10141)** Digital (or ask user if different)
- **JIRA Title** [component] Epic title (clear and descriptive)
- **JIRA Description** Comprehensive description including:
  - Problem Statement
  - Proposed Solution
  - Implementation Components
  - Open Questions (if any)
  - References (related files, existing patterns)
  - Success Criteria
- **JIRA Acceptance Criteria (customfield_10039)** Use simple text string format:
  ```
  "customfield_10039": "- Acceptance criteria A\n- Acceptance criteria B\n- Acceptance criteria C"
  ```
  **Note:** Rich text document format (with bulletList/paragraph structures) is NOT supported via API and will cause silent failures. Use simple text strings with newlines instead.

## Implementation Strategy - Optimized Workflow

Based on testing with DE-151085, here is the **most efficient** way to create JIRA epics:

### Step 1: Create Epic with Basic Fields

Use `mcp__atlassian__jira_create_issue` with basic fields that work reliably:

```python
mcp__atlassian__jira_create_issue(
    project_key="DE",
    summary="[Component] Epic title",
    issue_type="Epic",
    description="Comprehensive epic description...",
    components="DX Platform",
    additional_fields={
        "priority": {"name": "P2"}
    }
)
```

**✅ This works!** Basic epic creation with project, summary, type, description, components, and priority.

**❌ DO NOT include these in initial creation** - they cause silent failures or errors:
- `customfield_10040` (Team Name)
- `customfield_10141` (Product Area)
- `parent` field (not applicable for epics)

### Step 2: Update Story Points

Use `mcp__atlassian__jira_update_issue` to add story points:

```python
mcp__atlassian__jira_update_issue(
    issue_key="DE-XXXXX",  # Newly created epic
    fields={"customfield_10038": 3}  # Story points
)
```

**✅ This works!** Story points can be updated separately.

### Step 3: Update Acceptance Criteria

Use `mcp__atlassian__jira_update_issue` to add acceptance criteria:

```python
mcp__atlassian__jira_update_issue(
    issue_key="DE-XXXXX",
    fields={"customfield_10039": "- Criteria A\n- Criteria B\n- Criteria C"}
)
```

**✅ This works!** Acceptance criteria with simple text format.

### Step 4: Inform User About Manual Updates Required

The following fields **cannot be set via API** and must be updated manually in JIRA UI:

**Manual Updates Required:**
- **Team Name** (customfield_10040): Should be set to "[team name]" (e.g., "DF-Sandy")
- **Product Area** (customfield_10141): Should be set to "Digital" (or as specified)

Provide the user with:
1. The JIRA epic URL
2. Clear instructions on which fields need manual updates
3. The values that should be set for those fields

## Key Findings from Testing

### ✅ What Works:
1. **Basic Epic Creation**: project_key, summary, issue_type, description, components, priority
2. **Separate Story Points Update**: Can be updated after creation via separate call
3. **Separate Acceptance Criteria Update**: Works with simple text format (with `\n` for newlines)

### ❌ What Doesn't Work:
1. **Team Name Field During or After Creation**: customfield_10040 fails via API - needs manual update
2. **Product Area Field**: customfield_10141 fails via API - needs manual update
3. **Rich Text Format for Acceptance Criteria**: Use simple strings, not document structures

### 💡 Best Practice:
- Use a **3-step process**: Create (step 1), update story points (step 2), update acceptance criteria (step 3)
- Inform user about manual updates needed (step 4)
- This requires 3 API calls total, which is acceptable for epic creation

## Epic Description Template

When creating the description, use this structure:

```markdown
## Problem Statement

[Describe the problem being solved, including real-world impact if applicable]

## Proposed Solution

[High-level solution approach]

### Scope
- **Initial Target**: [What will be done first]
- **Future Expansion**: [What might come later]

### Implementation Components

1. **Component A** ([repository/service])
   - Detail 1
   - Detail 2

2. **Component B** ([repository/service])
   - Detail 1
   - Detail 2

## Open Questions

**Question 1: [Topic]**
- [Question details]
- **Decision needed**: [What needs to be decided]
- **Options**:
  - Option A: [Description]
  - Option B: [Description]

## References

- **Related Files/Repositories**:
  - `path/to/file.ext` - Description

- **Existing Patterns**:
  - Pattern 1
  - Pattern 2

- **Related Feature Toggles/Configuration**:
  - Feature 1
  - Feature 2

## Success Criteria

- Success criterion 1
- Success criterion 2
- Success criterion 3
```

## Acceptance Criteria Format

Acceptance criteria should be comprehensive and cover all aspects:

```
- [Repository/Component] changes implemented with [specific details]
- Feature toggles created and implemented ([list feature toggle names])
- Database migrations created for [specific configurations]
- UI/API updates completed for [specific functionality]
- Decision made and implemented for [open question]
- Documentation updated with [specific topics]
- Rollout plan created with [specific steps/environments]
- Monitoring and alerting configured for [specific events]
- Performance testing completed to ensure [specific metrics]
```

## User Questions to Ask

Before creating the epic, gather this information:

1. **Team Name**: Which team should own this epic?
   - Options: DF-Sandy, Digital Prague, Platform Pune, etc.

2. **Priority**: What is the priority level?
   - P1 (Critical), P2 (High), P3 (Medium), P4 (Low)

3. **Story Points**: How large is this epic?
   - 1 (Small), 2 (Medium), 3 (Medium-Large), 5 (Large)

4. **Component**: Which component does this belong to?
   - Usually "DX Platform" but confirm with user

## Common Pitfalls to Avoid

1. **Don't try to set Team Name via API** - it will fail, inform user to set manually
2. **Don't try to set Product Area via API** - it will fail, inform user to set manually
3. **Don't use rich text format for acceptance criteria** - use simple text strings with `\n` for line breaks
4. **Don't forget to ask for user confirmation** before creating the epic
5. **Don't skip informing user about manual updates** - they need to know what to set in JIRA UI

## Error Handling

If you encounter "Error calling tool" messages:
- First, verify you're not including `customfield_10040` or `customfield_10141` in create or update calls
- Second, check that acceptance criteria is using simple text format, not rich text document format
- If errors persist, try creating with minimal fields first, then update with additional fields

## Example Workflow

1. Ask user for team name, priority, story points, and component
2. Show summary of epic details for user confirmation
3. Create epic with basic fields (project, summary, type, description, components, priority)
4. Update epic with story points (separate call)
5. Update epic with acceptance criteria (separate call)
6. Inform user about manual updates needed:
   - "Epic created successfully: [JIRA URL]"
   - "Please manually update in JIRA UI:"
   - "  - Set Team Name to: [team name]"
   - "  - Set Product Area to: Digital"
