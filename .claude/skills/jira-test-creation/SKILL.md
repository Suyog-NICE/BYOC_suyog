---
name: "JIRA: Create Test"
description: "Create new JIRA Test issues with proper fields, priority, epic linking, and Xray Test Type for the Digital team"
when_to_use: "When user requests creating new JIRA Test issues to track test cases for automated or manual testing"
allowed-tools: "mcp__atlassian__jira_create_issue_link, mcp__atlassian__jira_get_issue, mcp__atlassian__jira_search, mcp__atlassian__jira_get_transitions, mcp__atlassian__jira_transition_issue, AskUserQuestion, Bash"
---

# Create Test Issues in JIRA

Use this skill to create JIRA issues with type **Test** via the Xray Cloud GraphQL API. This creates the JIRA issue, sets all custom fields, AND sets the Xray test type in a single API call.

## JIRA Fields

- **JIRA Project Key** DE (CX_Digital_Engagement)
- **JIRA Type** Test
- **JIRA Priority** P1 | P2 | P3 | P4 (default P2)
- **JIRA Summary** Descriptive test case name following team conventions
- **JIRA Components** DX Platform (or ask user)
- **Team Name** (`customfield_10098`, dropdown) - e.g., DX-Platform-Prague, DX-Platform-Sandy, DX-Chat
- **Regression** (`customfield_10055`, dropdown) - Yes or No
- **Automated By** (`customfield_10075`, user picker) - person who automated the test (optional)
- **Automated Date** (`customfield_10064`, datetime) - when the test was automated (optional)
- **JIRA Description** (optional) Free-text description, e.g. link to repo, spec file name, test scenario details
- **Epic Link** (optional) Link via "Test" link type to parent epic. This only creates a traceability relationship — it does not affect the epic's workflow or block its closure
- **Test Type** Manual | Automated[Generic] (set at creation time via Xray API)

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

## Prerequisites

The following must be configured in the dx-claude `.env` file (at the repository root):
- `XRAY_CLIENT_ID` - Xray Cloud API client ID
- `XRAY_CLIENT_SECRET` - Xray Cloud API client secret
- `JIRA_AUTOMATED_BY_ACCOUNT_ID` - JIRA account ID for the "Automated By" field (optional)

If these are not set, inform the user and point them to `.env.dist` for setup instructions.

## Implementation Workflow

### Step 1: Gather Information

Ask the user for:
1. **How many test issues** to create
2. **Summary names** for each test (or a pattern to generate from)
3. **Description** (optional) - free text, e.g. link to repo/spec file, test scenario details
4. **Priority** (default P2)
5. **Team Name** (e.g., DX-Platform-Prague, DX-Platform-Sandy, DX-Chat)
6. **Components** (default: DX Platform)
7. **Parent epic** to link to (optional, uses "Test" link type)
8. **Regression** - Yes or No (default: ask user)
9. **Automated By** - defaults to `JIRA_AUTOMATED_BY_ACCOUNT_ID` from `.env`. User can override with a different email or account ID.
10. **Automated Date** - when the test was automated (optional). User may provide natural language like "now", "yesterday 9am", "yesterday 12:30pm" -- convert to ISO 8601 datetime format for the API. Determine the user's timezone from context or ask if unclear.
11. **Test Type** - Manual or Automated[Generic]
12. **Test Set** - existing Test Set to assign to, or create new one (optional). Naming convention: `DFO-<Framework>-<Area>-<SubArea>`

### Step 2: Confirm Before Creating

Present a numbered list of all test issues that will be created with all field values. Get user confirmation before proceeding.

### Step 3: Create Test Issues via Xray API

Authenticate with Xray and create all issues using the `createTest` GraphQL mutation. This sets ALL fields (JIRA fields + test type) in a single call per issue.

```bash
# Load credentials from dx-claude .env (run from dx-claude root)
source .env

# Authenticate
XRAY_TOKEN=$(curl -s "https://xray.cloud.getxray.app/api/v2/authenticate" \
  -H "Content-Type: application/json" \
  -d "{\"client_id\":\"${XRAY_CLIENT_ID}\",\"client_secret\":\"${XRAY_CLIENT_SECRET}\"}" | tr -d '"')

# Create a test issue with all fields
QUERY='mutation {
  createTest(
    testType: { name: "Automated[Generic]" }
    jira: {
      fields: {
        summary: "[positive] RBAC - Internal threads - validate ...",
        project: { key: "DE" },
        issuetype: { name: "Test" },
        priority: { name: "P2" },
        components: [{ name: "DX Platform" }],
        customfield_10098: { value: "DX-Platform-Prague" },
        customfield_10055: { value: "Yes" },
        customfield_10075: { accountId: "'"${JIRA_AUTOMATED_BY_ACCOUNT_ID}"'" },
        customfield_10064: "2026-03-20T10:00:00.000+0200"
      }
    }
  ) {
    test { issueId jira(fields: ["key", "summary"]) }
    warnings
  }
}'

RESULT=$(curl -s "https://xray.cloud.getxray.app/api/v2/graphql" \
  -H "Authorization: Bearer $XRAY_TOKEN" \
  -H "Content-Type: application/json" \
  -d "$(python3 -c "import json; print(json.dumps({'query': '''$QUERY'''}))")")

echo "$RESULT" | python3 -m json.tool
```

**Field format reference:**
- **Dropdown fields** (Team Name, Regression): `{ value: "Option Text" }`
- **User picker** (Automated By): `{ accountId: "..." }` -- get account ID from user email via JIRA search if needed
- **Datetime** (Automated Date): ISO 8601 string `"YYYY-MM-DDTHH:mm:ss.SSS+ZZZZ"`. Convert user's natural language (e.g., "now", "yesterday 9am", "yesterday 12:30pm") to this format. Determine the user's timezone from context or ask if unclear.
- **Description**: Plain text string in the `description` field. Omit if not provided by the user.
- **Priority**: `{ name: "P2" }`
- **Test Type**: `{ name: "Manual" }` or `{ name: "Automated[Generic]" }` -- do NOT use just `"Generic"`

Omit optional fields (Automated By, Automated Date) from `jira.fields` if not provided by the user.

**Batch creation**: For multiple issues, run parallel bash processes (up to 8 at a time). Each `createTest` call is independent. Collect the `issueId` and `key` from each response for the epic linking step.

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

### Step 5: Transition Test to Active Status (Optional)

Ask the user if they want to transition the tests to **Active** status. If yes, move each test through the workflow:
1. **Design** → **Reviewing** (transition the issue)
2. **Reviewing** → **Active** (transition the issue)

Use `mcp__atlassian__jira_get_transitions` to find the available transition IDs, then `mcp__atlassian__jira_transition_issue` to move each test. Process in parallel for bulk operations.

### Step 6: Assign to Test Set (Optional)

Ask the user if the tests should be assigned to a **Test Set**. If yes:
- Ask which Test Set to use, or whether to create a new one
- **Test Set naming convention**: `DFO-<Framework>-<Area>-<SubArea>`, e.g. `DFO-Cypress-Workflow_Automation-Schedulers`
- If no suitable Test Set exists, create one following the naming convention above

If the user declines or has no Test Set in mind, skip this step entirely.

### Step 7: Provide Summary

Output a table mapping all created JIRA keys to their summaries so the user can reference them. Include a JQL filter query to find all created issues:

```
project = DE AND key >= DE-XXXXX AND key <= DE-YYYYY AND issuetype = Test ORDER BY key ASC
```

## Batch Creation Pattern

When creating many test issues (e.g., from parameterized test cases), follow this pattern:

1. **Identify the matrix** - e.g., 2 query params x 4 agent scenarios = 8 tests per file
2. **Generate summaries** from the test matrix
3. **Create in parallel** - batch 8 `createTest` calls at a time (each sets all fields + test type)
4. **Link in parallel** - batch 16 epic links at a time
5. **Output mapping table** - JIRA key to summary for code integration

## Xray API Reference

- **Auth endpoint**: `https://xray.cloud.getxray.app/api/v2/authenticate`
- **GraphQL endpoint**: `https://xray.cloud.getxray.app/api/v2/graphql`
- **Credentials**: `XRAY_CLIENT_ID` and `XRAY_CLIENT_SECRET` env vars in `.env` (dx-claude root)
- **Token lifetime**: ~24 hours -- always authenticate fresh before bulk operations
- **`createTest` mutation**: Creates JIRA issue + sets Xray test type in one call
- **`jira` arg**: Accepts standard JIRA issue fields JSON including custom fields
- **`testType` arg**: `{ name: "Manual" }` or `{ name: "Automated[Generic]" }`
- **Return type**: `{ test { issueId jira(fields: ["key", "summary"]) } warnings }`

## Error Handling

- **Xray auth fails**: Credentials may have been rotated. Retrieve the current values from the approved secret store (e.g., KeePass) and update `.env`.
- **Xray "no valid active user" error**: The API key is tied to a deactivated user. Check that `.env` has the correct `XRAY_CLIENT_ID`.
- **Test Type shows "Generic" instead of "Automated[Generic]"**: Must use full name `"Automated[Generic]"`, not just `"Generic"`.
- **Custom field rejected**: Verify the field ID and value format. Use `mcp__atlassian__jira_search` to inspect existing issues and confirm the correct field IDs and formats.
- **Link type not found**: Use exact link type name `"Test"` (case-sensitive).
- **MCP tool fails on first call**: Wait 3 seconds and retry. First-call failures are common due to MCP server initialization.
