---
name: "QA Task Creator"
description: "Create standard QA tasks for epics with predefined fields for team DX-Platform-Pune"
when_to_use: "When user requests creating QA tasks for epic(s) or provides epic ID(s) with /qa-task-creator command"
allowed-tools: "mcp__atlassian__jira_get_issue, mcp__atlassian__jira_create_issue, mcp__atlassian__jira_search, AskUserQuestion"
---

# QA Task Creator

## Purpose
Creates 4 standard QA tasks per epic: Test Case Creation, Regression Testing, Quality Review, and Test Execution. Supports batch processing, auto-resolution of assignee/sprint, dynamic fix version, and dry-run mode.

## Usage
```bash
# Basic
/qa-task-creator DE-158728

# All options
/qa-task-creator DE-158728 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"

# Batch processing
/qa-task-creator DE-158728 DE-158729 DE-158730

# Dry run (preview only)
/qa-task-creator DE-158728 --dry-run
```

## Instructions

### 1. Parse Input
- Extract epic ID(s) from URL or direct input (supports multiple)
- Parse flags: `--assignee`, `--sprint`, `--fix-version`, `--dry-run`

### 2. Resolve Optional Parameters

**Assignee:** Display name → account ID
```javascript
const result = await jira_search({ jql: `assignee ~ "${name}" OR displayName ~ "${name}"` });
const accountId = result.issues[0]?.fields?.assignee?.accountId;
// Warn if not found, continue with unassigned
```

**Sprint:** Sprint name → sprint ID
```javascript
const result = await jira_search({ jql: `sprint = "${name}" AND project = DE` });
const sprintId = result.issues[0]?.fields?.customfield_10020?.[0]?.id;
// Fallback: search openSprints() and match by name
// Warn if not found, continue without sprint
```

**Fix Version:** Use name directly (no resolution needed)

### 3. Fetch Epic Details
For each epic:
- Get epic key, summary, description, acceptance criteria
- Search related stories: `"Epic Link" = EPIC-KEY`
- Extract up to 50 related stories for context
- Skip if epic not found (batch mode)

### 4. Prepare Task Descriptions

Use this template for all 4 tasks (customize per task type):

```markdown
## Purpose
[Task-specific purpose statement]

## Epic Context
**Epic Link:** https://nice-ce-cxone-prod.atlassian.net/browse/[EPIC-KEY]
**Acceptance Criteria:** [EXTRACTED-AC or "See epic for details"]
**Related Stories:** [LIST or "None found"]

## [Task-Specific Sections]
[Deliverables, Test Scope, Review Areas, etc.]

## Acceptance Criteria
- [ ] [Task-specific acceptance criteria]

## Related Epic
[EPIC-KEY] [Epic Summary]
```

**Task Types:**
1. `[QA] Test case creation for {EPIC-KEY}` - Issue Type: Task
2. `[QA] Regression testing for {EPIC-KEY}` - Issue Type: Task
3. `[QA] Quality review for {EPIC-KEY}` - Issue Type: Task
4. `Test Execution for {EPIC-KEY}` - Issue Type: Test Execution (fallback to Task)

**See REFERENCE.md for complete task templates.**

### 5. Build Common Fields
```javascript
const fields = {
  project: { key: projectKey },  // from epic key
  issuetype: { name: issueTypeName },
  summary: taskSummary,
  description: taskDescription,
  priority: { name: "P3" },
  labels: ["QA", "qa-task", epicKey],
  customfield_10098: "DX-Platform-Pune",  // Team Name
  customfield_10286: "Manual Testing",    // Task Type
  customfield_10014: epicKey              // Epic Link
};

// Add optional fields if resolved
if (assigneeAccountId) fields.assignee = { accountId: assigneeAccountId };
if (sprintId) fields.customfield_10020 = sprintId;
if (fixVersion) fields.fixVersions = [{ name: fixVersion }];
```

### 6. Preview & Confirm
Show summary for all epics and tasks. Format:
```markdown
## QA Tasks Preview
Epic: DE-158728 - Title
Config: Team=DX-Platform-Pune, Assignee=Suyog Kumar (resolved), Sprint=Sprint 42 (resolved), Fix Version=2024.1

Tasks (4):
1. [QA] Test case creation
2. [QA] Regression testing  
3. [QA] Quality review
4. Test Execution (will fallback to Task if type unavailable)

Total: 4 tasks × N epics

[If --dry-run: Exit here with "DRY RUN - No tasks created"]
[Else: "Create these tasks?" (yes/no)]
```

### 7. Create Tasks in JIRA
For each task:
- Use `jira_create_issue` with fields from step 5
- For Test Execution: try "Test Execution" type first, fallback to "Task" if not available
- Track success/failure per task
- Continue on errors (don't abort batch)

### 8. Report Results
**Success:**
```markdown
✅ Created 4 tasks for epic DE-158728:
1. DE-159001: [QA] Test case creation
2. DE-159002: [QA] Regression testing
3. DE-159003: [QA] Quality review
4. DE-159004: Test Execution
   ℹ️ Created as 'Task' (Test Execution type not available)

Summary: 4/4 tasks created across 1 epic
```

**Partial failure:**
```markdown
⚠️ Partial Success
✅ Created: DE-159001, DE-159002
❌ Failed: Task 3 - [error], Task 4 - [error]

Action: Check permissions/field config, retry failed tasks
```

## Important Rules

1. **Always fetch epic first** to validate and get details
2. **Auto-resolve parameters** (assignee→accountId, sprint→sprintId) before creating
3. **Warn, don't fail** if resolution fails (continue with unassigned/no sprint)
4. **Preview before creating** (except dry-run mode skips confirmation)
5. **Use exact field values**: Team="DX-Platform-Pune", TaskType="Manual Testing", Priority="P3"
6. **Fallback for Test Execution**: Try "Test Execution" type, fallback to "Task" automatically
7. **Batch processing**: Process epics sequentially, continue on failures
8. **Replace placeholders** in descriptions: [EPIC-KEY], [Epic Summary], [EPIC-URL], [ACCEPTANCE-CRITERIA], [RELATED-STORIES]

## Field Mappings

**Custom Fields:**
- `customfield_10098` - Team Name: "DX-Platform-Pune"
- `customfield_10286` - Task Type: "Manual Testing"
- `customfield_10014` - Epic Link
- `customfield_10020` - Sprint (requires sprint ID, not name)

**System Fields:**
- `assignee` - Requires `{ accountId: "..." }` not display name
- `fixVersions` - Array: `[{ name: "2024.1" }]`
- `priority` - `{ name: "P3" }`

**See REFERENCE.md for JQL queries and detailed mappings.**

## Error Handling

**Epic not found:**
```
⚠️ Epic DE-158728 not found. Check ID or permissions. Skipping...
```

**Assignee/Sprint not found:**
```
⚠️ User "Name" not found. Tasks will be unassigned.
⚠️ Sprint "Name" not found. Tasks created without sprint.
```

**Permission error:**
```
❌ Cannot create tasks in project DE. Contact JIRA admin for permissions.
```

## Examples

**Basic usage:**
```bash
/qa-task-creator DE-158728
# Fetches epic, shows preview, creates 4 tasks
```

**All options:**
```bash
/qa-task-creator DE-158728 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"
# Resolves assignee→accountId, sprint→sprintId, creates 4 configured tasks
```

**Batch:**
```bash
/qa-task-creator DE-158728 DE-158729 DE-158730
# Creates 12 tasks (4 per epic) across 3 epics
```

**Dry run:**
```bash
/qa-task-creator DE-158728 --dry-run
# Shows preview, exits without creating. Outputs command to run without --dry-run
```

## Notes

- Tasks are separate issues (not subtasks), linked via Epic Link field
- Task descriptions include epic context (acceptance criteria, related stories)
- All 4 tasks use same config (Team, Priority, Task Type)
- Auto-resolution gracefully handles missing users/sprints
- Test Execution type automatically falls back to Task if unavailable

## Version & Author

**Version:** 2.0 (2026-04-13)  
**Team:** DX-Platform-Pune  
**Created by:** Suyog Kumar

**Changes in v2.0:** Assignee/sprint auto-resolution, fix version support, batch processing, dry-run mode, enhanced task descriptions with epic context, issue type fallback.

## Related
- **REFERENCE.md** - Complete task templates, field details, troubleshooting
- **jira-test-case-generator** - Creates detailed test case scenarios (use after test case creation task)
- **jira-story-creation** - Create JIRA stories
