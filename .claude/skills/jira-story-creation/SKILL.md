---
name: "JIRA: Create Story"
description: "Create a new JIRA Story with proper structure, fields, and acceptance criteria for the Digital Prague team"
when_to_use: "When user requests creating a new JIRA story or ticket for development work"
allowed-tools: "mcp__atlassian__jira_create_issue, mcp__atlassian__jira_link_to_epic, mcp__atlassian__jira_update_issue, AskUserQuestion"
---

# Create Story in JIRA

**⚠️ Check for Specialized JIRA Skills First**: This is a general-purpose JIRA story creation skill. Before using this skill, check if there are more specific JIRA skills available for your particular use case (e.g., feature toggle removal, specific ticket archetypes, etc.). Use specialized skills when available as they provide tailored templates and guidance.

When creating Story in JIRA, please ensure the ticket includes the following sections and details to facilitate clear understanding and execution of the task.
The **Acceptance Criteria** belong only in the **JIRA Acceptance Criteria (customfield_10039)**, do not include them in the **JIRA Description**.

Write a summary before actually executing the creation of the ticket and ask user for confirmation. In the summary, each field should be on its own line.

## JIRA Fields

- **JIRA Project Name** CX_Digital_Engagement
- **JIRA Project Key** DE
- **JIRA Type** Story
- **JIRA Team Name** Digital Prague
- **JIRA Components** DX Platform
- **JIRA Priority** P1 | P2 | P3 | P4 (usually use P2 or P3)
- **JIRA Story Points (customfield_10038)** 1 | 2 | 3 | 5 (1 being very small effort, 5 being very large effort)
- **JIRA Release Method (customfield_10150)** {"id": "12490"} (Pipeline)
- **JIRA Title** [component] Story title
- **JIRA Description** Detailed description of the task, including context, rationale, and any relevant links or references.
- **JIRA Acceptance Criteria (customfield_10039)** Use simple text string format:
  ```
  "customfield_10039": "- Acceptance criteria A\n- Acceptance criteria B\n- Acceptance criteria C"
  ```
  **Note:** Rich text document format (with bulletList/paragraph structures) is NOT supported via API and will cause silent failures. Use simple text strings with newlines instead.

## Implementation Strategy - Optimized Workflow

Based on extensive testing, here is the **most efficient** way to create JIRA stories:

### Step 1: Create Story with All Fields (Except Parent)

Use `mcp__atlassian__jira_create_issue` with ALL fields in a single call:

```python
mcp__atlassian__jira_create_issue(
    project_key="DE",
    summary="[Component] Story title",
    issue_type="Story",
    description="Detailed description...",
    components="DX Platform",
    additional_fields={
        "priority": {"name": "P4"},
        "customfield_10038": 1,  # Story points
        "customfield_10150": {"id": "12490"},  # Release method
        "customfield_10039": "- Acceptance criteria A\n- Acceptance criteria B"  # Simple text format
    }
)
```

**✅ This works!** You can include components, priority, story points, release method, and acceptance criteria all at once.

**❌ DO NOT include `parent` field** - it causes silent failures during creation.

### Step 2: Link to Parent Epic (If Applicable)

If the story should be under a parent epic, use `mcp__atlassian__jira_link_to_epic` as a separate step:

```python
mcp__atlassian__jira_link_to_epic(
    issue_key="DE-XXXXX",  # Newly created story
    epic_key="DE-YYYYY"    # Parent epic
)
```

## Key Findings from Testing

### ✅ What Works:
1. **All-in-one Creation**: All fields (components, priority, story points, release method, acceptance criteria) can be set during a single story creation call
2. **Multi-field Updates**: Multiple fields can be updated together in a single `jira_update_issue` call
3. **Simple Text Format**: Acceptance criteria works perfectly with simple text strings (with `\n` for newlines)

### ❌ What Doesn't Work:
1. **Parent Field as Object**: `"parent": {"key": "DE-XXXXX"}` causes silent failures
2. **Rich Text Format**: Acceptance criteria with bulletList or paragraph document structures fails with generic errors

### 💡 Best Practice:
- Use a **2-step process**: Create with all fields (step 1), then link to parent (step 2)
- This is MORE efficient than updating fields one-by-one
- Only requires 2 API calls total instead of 5+

### 📌 Alternative: Parent Field as String
If you need to set the parent during creation (e.g., batch creating many stories under one epic), you can use `"parent": "DE-XXXXX"` (plain string) in `additional_fields`. This works but the 2-step approach is preferred as it reduces potential issues.

## Common Pitfalls to Avoid

1. **Don't update fields one-by-one** - you can set multiple fields together in a single call (except parent during creation)
2. **Don't use rich text format for acceptance criteria** - use simple text strings with `\n` for line breaks
3. **Don't include parent as object during creation** - use `jira_link_to_epic` as a second step, or pass parent epic as plain string iff it already exists
4. **Don't forget to ask for user confirmation** before creating the story
5. **Asterisk inside `{{ }}` monospace** — `{{*Interop.kt}}` renders as broken emphasis/bullet due to mcp-atlassian wiki conversion. Avoid `*` as first character inside monospace.
6. **Transitioning to Done requires Capitalize field** — if `customfield_10079` (Change Type / Capitalize) is not set, the Done transition fails with `Field Capitalize is required`. Set it via `jira_update_issue` before transitioning, or ensure it's set at creation time.
7. **`#` ordered lists corrupted by MCP tool** — JIRA wiki `#` for ordered lists gets converted to `h1.` headings by the mcp-atlassian markdown↔wiki conversion (known [Issue #786](https://deepwiki.com/sooperset/mcp-atlassian/6-content-formatting#jira-wiki-markup-to-markdown)). Use `*` bullet points instead when creating/updating via MCP API. `#` ordered lists only work when editing directly in the JIRA UI.

## Error Handling

If you encounter generic "Error calling tool" messages:
- First, verify you're not including `parent` in `additional_fields` during creation
- Second, check that acceptance criteria is using simple text format, not rich text document format
- If errors persist, try creating with minimal fields first, then update with additional fields
