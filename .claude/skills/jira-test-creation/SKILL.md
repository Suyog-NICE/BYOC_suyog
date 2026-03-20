---
name: "JIRA: Create Test"
description: "Create new JIRA Test issues with proper fields, priority, and epic linking for the Digital team"
when_to_use: "When user requests creating new JIRA Test issues to track test cases for automated or manual testing"
allowed-tools: "mcp__atlassian__jira_create_issue, mcp__atlassian__jira_create_issue_link, mcp__atlassian__jira_get_issue, AskUserQuestion"
---

# Create Test Issues in JIRA

Use this skill to create JIRA issues with type **Test**. Test issues represent individual test cases and are typically linked to an epic or story they validate.

## JIRA Fields

- **JIRA Project Key** DE (CX_Digital_Engagement)
- **JIRA Type** Test
- **JIRA Priority** P1 | P2 | P3 | P4 (default P2)
  - **CRITICAL**: Use `{"name": "P2"}` format, NOT `{"name": "High"}`
- **JIRA Summary** Descriptive test case name following team conventions
- **JIRA Components** DX Platform (or ask user)
- **JIRA Team Name** - **ASK USER** which team should own this test (e.g., DX-Platform-Prague, DX-Platform-Sandy, DX-Chat, etc.)
- **Epic Link** (optional) Link via "Test" link type to parent epic
- **Regression** Yes or No - whether this is a regression test
- **Automated By** Name of the person who automated the test (optional)
- **Automated On** Date when the test was automated (optional)

## Summary Naming Conventions

Test summaries in the DE project follow this pattern:

```
[positive|negative] <Context> - <Feature Area> - validate <subject> can [NOT] <action> with <conditions>
```

Examples from existing tests:
- `[positive] RBAC - Internal contacts - validate internal contact can be searched for with caseId and includeInternal = 1`
- `[positive] Feature OFF - RBAC - Internal threads - validate internal thread can NOT be searched for with threadId and isInternal = 1`

Key elements:
- **[positive]** or **[negative]** prefix indicates the test type
- **Feature OFF** prefix when testing with a feature toggle disabled
- **can** / **can NOT** indicates expected outcome
- Conditions describe the specific query parameters or agent roles

## Implementation Workflow

### Step 1: Gather Information

Ask the user for:
1. **How many test issues** to create
2. **Summary names** for each test (or a pattern to generate from)
3. **Priority** (default P2)
4. **Team** - which team should own these tests (e.g., DX-Platform-Prague, DX-Platform-Sandy, DX-Chat)
5. **Components** (default: DX Platform)
6. **Parent epic** to link to (optional, uses "Test" link type)
7. **Regression** - Yes or No (is this a regression test?)
8. **Automated By** - who automated the test (optional)
9. **Automated On** - date when the test was automated (optional)

### Step 2: Confirm Before Creating

Present a numbered list of all test issues that will be created. Get user confirmation before proceeding.

### Step 3: Create Test Issues

Create issues in parallel batches (up to 8 at a time) for efficiency:

```python
mcp__atlassian__jira_create_issue(
    project_key="DE",
    summary="[positive] RBAC - Internal threads - validate internal thread can be searched for with threadId and includeInternal = 1",
    issue_type="Test",
    components="DX Platform",
    additional_fields={
        "priority": {"name": "P2"}
    }
)
```

Record all created issue keys for the next step.

### Step 4: Link to Epic (If Applicable)

Link each created test issue to the parent epic using the "Test" link type:

```python
mcp__atlassian__jira_create_issue_link(
    link_type="Test",
    inward_issue_key="DE-161250",   # the test issue
    outward_issue_key="DE-151776"   # the epic
)
```

Link in parallel batches (up to 16 at a time) for efficiency.

### Step 5: Provide Summary

Output a table mapping all created JIRA keys to their summaries so the user can reference them. Include a JQL filter query to find all created issues:

```
project = DE AND key >= DE-XXXXX AND key <= DE-YYYYY AND issuetype = Test ORDER BY key ASC
```

### Step 6: Inform User About Manual Updates

Remind the user that the following fields **cannot be set reliably via API** and need manual update in JIRA UI:
- **Team Name** (customfield_10040) - set to the team discussed in Step 1
- **Product Area** (customfield_10141) - should be set to "Digital" (or as specified)
- **Regression** - Yes/No field indicating if this is a regression test
- **Automated By** - name of the person who automated the test
- **Automated On** - date when the test was automated

## Batch Creation Pattern

When creating many test issues (e.g., from parameterized test cases), follow this pattern:

1. **Identify the matrix** - e.g., 2 query params x 4 agent scenarios = 8 tests per file
2. **Generate summaries** from the test matrix
3. **Create in parallel** - batch 8 issues at a time
4. **Link in parallel** - batch 16 links at a time
5. **Output mapping table** - JIRA key to summary for code integration

## Fields That Need Manual Update

These fields cannot be set reliably via API and must be updated in JIRA UI after creation:
- **Team Name** (customfield_10040) - set to the owning team
- **Product Area** (customfield_10141) - set to "Digital" or as specified
- **Regression** - Yes/No indicating if this is a regression test
- **Automated By** - name of the person who automated the test
- **Automated On** - date when the test was automated

## Error Handling

- **MCP tool fails on first call**: Wait 3 seconds and retry. First-call failures are common due to MCP server initialization.
- **"Error calling tool" message**: Verify priority uses `P1`-`P4` format (not High/Medium/Low).
- **Link type not found**: Use exact link type name `"Test"` (case-sensitive).
