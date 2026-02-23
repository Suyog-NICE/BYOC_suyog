---
name: "JIRA: Create Bug"
description: "Create a new JIRA Bug with proper fields, priority format, and JIRA wiki markup description for the Digital team"
when_to_use: "When user requests creating a new JIRA bug ticket to report a defect or unexpected behavior"
allowed-tools: "mcp__atlassian__jira_create_issue, mcp__atlassian__jira_update_issue, mcp__atlassian__jira_link_to_epic, AskUserQuestion"
---

# Create Bug in JIRA

**⚠️ Bug vs Story**: Use this skill for Bugs (defects/unexpected behavior). For feature work or development tasks, use the `jira-story-creation` skill instead. For large bodies of work, use `jira-epic-creation`.

When creating a Bug in JIRA, gather the necessary information from the user, present a summary for confirmation, then create the ticket using the correct field formats documented below.

## JIRA Fields

- **JIRA Project Name** CX_Digital_Engagement
- **JIRA Project Key** DE
- **JIRA Type** Bug
- **JIRA Team Name** - **ASK USER** which team should own this bug (e.g., DX-Platform-Prague, DX-Platform-Sandy, DX-Chat, etc.)
- **JIRA Components** DX Platform (or ask user)
- **JIRA Priority** P1 | P2 | P3 | P4
  - **CRITICAL**: Use `{"name": "P2"}` format, NOT `{"name": "High"}`
- **JIRA Release Method (customfield_10150)** `{"id": "12490"}` (Pipeline)
- **JIRA Title** Clear, specific summary of the bug
- **JIRA Description** Must use **JIRA wiki markup** (NOT markdown) - see template below. The wiki markup template is specifically for the `description` field passed to the JIRA API.
- **JIRA Labels** (optional) Pass as `{"labels": ["label-name"]}` in `additional_fields`

## Critical Format Requirements

| Field | Correct | Wrong |
|-------|---------|-------|
| Priority | `{"name": "P2"}` | `{"name": "High"}` or `{"name": "Medium"}` |
| Description | JIRA wiki markup (`h3.`, `*bold*`, `{noformat}`) | Markdown (`###`, `**bold**`, `` ``` ``) |

## Description Template (JIRA Wiki Markup)

```
h3. *Environment:*

* [Environment name(s)]
* Endpoint: {noformat}[API endpoint if applicable]{noformat}
* Brand ID / Business Unit ID: [ID]

----

h3. *Description:*

[Clear description of the bug - what is happening and why it is incorrect]

----

h3. *Steps to Reproduce:*

# Step one
# Step two
# Step three

----

h3. *Expected Result:*

[What should happen]

h3. *Actual Result:*

[What actually happens]

----

h3. *Impact:*

* [Impact point 1]
* [Impact point 2]

----

h3. *Attachments:*

* [Screenshots, videos, or logs - attach to JIRA ticket after creation]

----

h3. *Related:*

* [Links to PRs, tickets, or documentation]
```

**JIRA Wiki Markup Quick Reference:**
- Headings: `h3.` (not `###`)
- Bold: `*text*` (not `**text**`)
- Unordered list: `* item` (not `- item`)
- Ordered list: `# item` (not `1. item`)
- Code/monospace: `{{text}}` (not `` `text` ``)
- Code block: `{noformat}text{noformat}` (not `` ``` ``)
- Links: `[label|url]` (not `[label](url)`)
- Horizontal rule: `----` (not `---`)

## Implementation Workflow

### Step 1: Confirm Issue Type

Ask the user whether the issue is a **bug** (defect/unexpected behavior) or a **feature change** (new functionality/enhancement).
- If the user confirms it is a **bug**, proceed to Step 2.
- If the user says it is a **feature change**, redirect them to the `jira-story-creation` skill (or `jira-epic-creation` for large bodies of work) and stop here.

### Step 2: Gather Information

Ask the user for:
1. **Summary**: What is the bug?
2. **Team**: Which team should own this bug? (e.g., DX-Platform-Prague, DX-Platform-Sandy, DX-Chat)
3. **Environment**: Where does it occur? Common environments:
   - **Lower**: NA1 Dev, NA1 Test, NA1 Staging, BE EU1 QA
   - **Production**: NA1 Prod, EU1 Prod, AU1 Prod, UK1 Prod, CA1 Prod, JP1 Prod
4. **Brand ID / Business Unit ID**: Which brand or business unit is affected?
5. **Steps to reproduce**: How to trigger the bug
6. **Expected vs actual result**: What should happen vs what does happen
7. **Priority**: P1-P4 (default P2 if not specified)
8. **Attachments**: Screenshots, videos, or logs (remind user to attach after ticket creation)
9. **Related links**: PRs, tickets, docs (optional)
10. **Parent epic**: Link to an epic? (optional)

### Step 3: Present Summary for Confirmation

Show the user all fields that will be set and ask for confirmation before creating.

### Step 4: Create Bug

```python
mcp__atlassian__jira_create_issue(
    project_key="DE",
    summary="Bug title here",
    issue_type="Bug",
    description="h3. *Environment:*\n\n* All environments\n\n----\n\nh3. *Description:*\n\n...",
    components="DX Platform",
    additional_fields={
        "priority": {"name": "P2"},
        "customfield_10150": {"id": "12490"}
    }
)
```

### Step 5: Link to Parent Epic (If Applicable)

```python
mcp__atlassian__jira_link_to_epic(
    issue_key="DE-XXXXX",
    epic_key="DE-YYYYY"
)
```

### Step 6: Inform User About Manual Updates

Fields that **cannot be set via API** and need manual update in JIRA UI:
- **Team Name** (customfield_10040)
- **Product Area** (customfield_10141): Should be set to "Digital" (or as specified)
- **Attachments** - screenshots, videos, or logs must be attached manually in JIRA UI after creation

## Key Findings from Testing

### ✅ What Works:
1. **Bug Creation**: project_key, summary, issue_type, description, components, priority, release method - all in a single call
2. **Separate Epic Linking**: Use `jira_link_to_epic` after creation

### ❌ What Doesn't Work:
1. **Parent Field During Creation**: Including `parent` in `additional_fields` causes silent failures - use `jira_link_to_epic` separately
2. **Team Name Field** (customfield_10040): Fails via API - needs manual update in JIRA UI
3. **Product Area Field** (customfield_10141): Fails via API - needs manual update in JIRA UI

### 💡 Best Practice:
- Use a **2-step process**: Create bug with all supported fields (step 1), then link to epic if needed (step 2)
- Inform user about manual updates needed (step 3)

## Error Handling

- **MCP tool fails on first call**: Wait 3 seconds and retry. First-call failures are common due to MCP server initialization.
- **Generic "Error calling tool" message**: Verify priority uses `P1`-`P4` format (not High/Medium/Low) and description uses JIRA wiki markup (not markdown).
- **Silent creation failure**: Check that `parent` field is NOT included in `additional_fields` during creation. Use `jira_link_to_epic` separately.

## Common Pitfalls

1. **Wrong priority format** - DE project uses P1/P2/P3/P4, not High/Medium/Low/Critical
2. **Markdown in description** - JIRA API `description` field expects wiki markup, not markdown
3. **Including parent during creation** - Causes silent failures; link to epic separately
4. **Forgetting user confirmation** - Always show summary and get approval before creating

## Example

Bug created for v3 API missing custom field validation:
- **Summary:** `DFO v3 API PUT /dfo/3.0/contacts/{contactId}/status missing required custom field validation on contact status change`
- **Priority:** P2 | **Components:** DX Platform
- **Result:** [DE-159004](https://nice-ce-cxone-prod.atlassian.net/browse/DE-159004)
