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
- **JIRA Team Name** - **ASK USER** which team should own this epic (e.g., DX-Platform-Prague, DX-Platform-Sandy, DX-Chat-Prague, DX-Channels-Ostrava, DX-DevOps-Prague, etc.)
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
- `parent` field (causes error during creation, but works via update after creation)

**✅ CAN be set via update after creation** (use `{"value": "..."}` format for option/dropdown fields):
- `customfield_10098` (Team Name) - e.g., `{"customfield_10098": {"value": "DX-Platform-Prague"}}`
- `customfield_10141` (LOB/Product Area) - e.g., `{"customfield_10141": {"value": "Digital"}}`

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

### Step 4: Update Team Name, Product Area, and Parent

Use `mcp__atlassian__jira_update_issue` to set dropdown fields and parent link:

```python
mcp__atlassian__jira_update_issue(
    issue_key="DE-XXXXX",
    fields={
        "customfield_10098": {"value": "DX-Platform-Prague"},  # Team Name (dropdown)
        "customfield_10141": {"value": "Digital"},              # LOB/Product Area (dropdown)
        "parent": {"key": "DE-143665"}                          # Parent Capability (if applicable)
    }
)
```

**✅ This works!** Key insight: dropdown/option fields require `{"value": "..."}` format, not plain strings.

**Common Team Name values** (pattern: `DX-<component>-<location>`): `DX-Platform-Prague`, `DX-Platform-Sandy`, `DX-Platform-Pune`, `DX-Chat-Prague`, `DX-Chat-MobileSDK-Prague`, `DX-Channels-Ostrava`, `DX-Channels-Pune`, `DX-Microservices-Pune`, `DX-DevOps-Prague`, `DX-Guide-US`, `DX-Admin-IND`.

**⚠️ Important**: The field ID for Team Name is `customfield_10098` (NOT `customfield_10040` which is a different field).

## Key Findings from Testing

### ✅ What Works:
1. **Basic Epic Creation**: project_key, summary, issue_type, description, components, priority
2. **Separate Story Points Update**: Can be updated after creation via separate call
3. **Separate Acceptance Criteria Update**: Works with simple text format (with `\n` for newlines)

### ❌ What Doesn't Work:
1. **Rich Text Format for Acceptance Criteria**: Use simple strings, not document structures
2. **Including parent, Team Name, or LOB in the initial create call** - set them via separate update

### 💡 Best Practice:
- Use a **4-step process**: Create (step 1), update story points (step 2), update acceptance criteria (step 3), update Team Name + LOB + parent (step 4)
- For dropdown/option fields, always use `{"value": "..."}` format
- Team Name field ID is `customfield_10098` (NOT `customfield_10040`)
- LOB/Product Area field ID is `customfield_10141`
- This requires 4 API calls total, which is acceptable for epic creation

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
   - Options follow pattern `DX-<component>-<location>`: DX-Platform-Prague, DX-Platform-Sandy, DX-Platform-Pune, DX-Chat-Prague, DX-Chat-MobileSDK-Prague, DX-Channels-Ostrava, DX-Channels-Pune, DX-Microservices-Pune, DX-DevOps-Prague, DX-Guide-US, DX-Admin-IND

2. **Priority**: What is the priority level?
   - P1 (Critical), P2 (High), P3 (Medium), P4 (Low)

3. **Story Points**: How large is this epic?
   - 1 (Small), 2 (Medium), 3 (Medium-Large), 5 (Large)

4. **Component**: Which component does this belong to?
   - Usually "DX Platform" but confirm with user

## Common Pitfalls to Avoid

1. **Don't use `customfield_10040` for Team Name** - the correct field is `customfield_10098`
2. **Don't pass plain strings for dropdown fields** - use `{"value": "..."}` format for option/select fields (Team Name, LOB)
3. **Don't use rich text format for acceptance criteria** - use simple text strings with `\n` for line breaks
4. **Don't forget to ask for user confirmation** before creating the epic
5. **Don't include parent, Team Name, or LOB in the initial create call** - set them via separate update after creation

## Error Handling

If you encounter "Error calling tool" messages:
- For "Specify a valid 'id' or 'name'" errors: You're passing a plain string for a dropdown field. Use `{"value": "..."}` format instead
- For Team Name errors: Make sure you're using `customfield_10098` (NOT `customfield_10040`)
- Check that acceptance criteria is using simple text format, not rich text document format
- If errors persist, try creating with minimal fields first, then update with additional fields

## Example Workflow

1. Ask user for team name, priority, story points, and component
2. Show summary of epic details for user confirmation
3. Create epic with basic fields (project, summary, type, description, components, priority)
4. Update epic with story points (separate call)
5. Update epic with acceptance criteria (separate call)
6. Update epic with Team Name, LOB/Product Area, and parent link (separate call):
   ```python
   fields={
       "customfield_10098": {"value": "DX-Platform-Prague"},
       "customfield_10141": {"value": "Digital"},
       "parent": {"key": "DE-143665"}
   }
   ```
7. Open the epic in the browser: `open https://nice-ce-cxone-prod.atlassian.net/browse/DE-XXXXX`
