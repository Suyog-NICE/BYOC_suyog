---
name: "QA Task Creator"
description: "Create standard QA tasks for epics with team inheritance from epic, auto-resolved assignee/sprint, optional labels, and batch processing"
when_to_use: "When user requests creating QA tasks for epic(s) or provides epic ID(s) with /qa-task-creator command"
allowed-tools: "mcp__atlassian__jira_get_issue, mcp__atlassian__jira_create_issue, mcp__atlassian__jira_search, AskUserQuestion"
---

# QA Task Creator

## Purpose
Creates 4 standard QA tasks per epic: Test Case Creation, Regression Testing, Quality Review, and Test Execution. Inherits team from epic, supports batch processing, auto-resolution of assignee/sprint, dynamic fix version, optional labels, and dry-run mode.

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

### 5. Determine Team from Epic
```javascript
// Read team from epic first
const epicTeam = epic.fields.customfield_10098; // Team field from epic

// If epic has no team, ask user for confirmation
if (!epicTeam) {
  await AskUserQuestion({
    questions: [{
      question: "Epic has no team assigned. Which team should these QA tasks use?",
      header: "Team",
      multiSelect: false,
      options: [
        { label: "DX-Platform-Pune", description: "Pune QA team" },
        { label: "Other", description: "Specify manually" }
      ]
    }]
  });
}
```

### 6. Build Common Fields
```javascript
const fields = {
  project: { key: projectKey },  // from epic key
  issuetype: { name: issueTypeName },
  summary: taskSummary,
  description: taskDescription,
  priority: { name: "P3" },  // Standard priority for QA tasks
  customfield_10098: epicTeam || "DX-Platform-Pune",  // Reuse team from epic
  customfield_10286: "Manual Testing",    // Task Type
  customfield_10014: epicKey              // Epic Link
};

// Add labels if configured (optional)
const useLabels = true; // Set to false if team doesn't use QA labels
if (useLabels) {
  fields.labels = ["QA", "qa-task", epicKey];
}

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
Config: Team=[from epic or user choice], Assignee=Suyog Kumar (resolved), Sprint=Sprint 42 (resolved), Fix Version=2024.1, Labels=[QA, qa-task, epic-key]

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
2. **Inherit team from epic** - read `customfield_10098` from epic, ask user if not set
3. **Auto-resolve parameters** (assignee→accountId, sprint→sprintId) before creating
4. **Warn, don't fail** if resolution fails (continue with unassigned/no sprint)
5. **Preview before creating** (except dry-run mode skips confirmation)
6. **Use exact field values**: TaskType="Manual Testing", Priority="P3" (standard for QA tasks)
7. **Labels are optional** - configure `useLabels` flag based on team preference
8. **Fallback for Test Execution**: Try "Test Execution" type, fallback to "Task" automatically
9. **Batch processing**: Process epics sequentially, continue on failures
10. **Replace placeholders** in descriptions: [EPIC-KEY], [Epic Summary], [EPIC-URL], [ACCEPTANCE-CRITERIA], [RELATED-STORIES]

## Field Mappings

**Custom Fields:**
- `customfield_10098` - Team Name (read from epic, fallback to user confirmation)
- `customfield_10286` - Task Type: "Manual Testing"
- `customfield_10014` - Epic Link
- `customfield_10020` - Sprint (requires sprint ID, not name)

**System Fields:**
- `assignee` - Requires `{ accountId: "..." }` not display name
- `fixVersions` - Array: `[{ name: "2024.1" }]`
- `priority` - `{ name: "P3" }` (standard for QA tasks)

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


## Notes

- **Task vs Subtask:** Tasks 1-3 are created as regular Task issues. Task 4 uses "Test Execution" issue type if available in the project, otherwise falls back to Task type. All are linked to the epic via the Epic Link field (not parent-child relationship).
- **Team inheritance:** Tasks automatically inherit the team from the epic. If epic has no team, user is prompted for confirmation.
- **Labels:** QA labels ("QA", "qa-task", epic-key) are optional and can be disabled if not used by your team.
- **Priority P3:** All QA tasks use P3 priority by default as they represent standard testing activities (not urgent bugs or critical features).
- **Task descriptions:** Include epic context (acceptance criteria, related stories) for better context.
- **Auto-resolution:** Gracefully handles missing users/sprints with warnings, continues task creation.
