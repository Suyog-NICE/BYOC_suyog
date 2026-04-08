---
name: "QA Task Creator"
description: "Create standard QA tasks for an epic with predefined fields for team DX-Platform-Pune"
when_to_use: "When user requests creating QA tasks for an epic or provides an epic ID with /qa-task-creator command"
allowed-tools: "mcp__atlassian__jira_get_issue, mcp__atlassian__jira_create_issue, AskUserQuestion"
---

# QA Task Creator

## Purpose
Automatically creates the standard set of QA tasks for any epic with predefined team, priority, and task type fields.

## Usage
```bash
/qa-task-creator DE-158728
/qa-task-creator DE-158728 --assignee "Suyog Kumar"
/qa-task-creator https://nice-ce-cxone-prod.atlassian.net/browse/DE-158728
```

## Instructions

When invoked with an epic ID or URL:

### 1. Parse Input
- Extract epic ID from URL if needed (e.g., DE-158728 from full URL)
- Parse optional arguments:
  - `--assignee "Name"`: Assign all tasks to this person
  - `--sprint "Sprint Name"`: Add tasks to specific sprint

### 2. Fetch Epic Details
- Use `mcp__atlassian__jira_get_issue` to fetch epic details
- Extract:
  - Epic key (e.g., DE-158728)
  - Epic summary/title
  - Epic description
- Verify epic exists and is accessible

### 3. Prepare Task List

Create these 4 tasks:

#### Task 1: Test Case Creation
```
Issue Type: Task
Summary: [QA] Test case creation
Description:
## Purpose
Create comprehensive test cases for epic [EPIC-KEY]: [Epic Summary]

## Deliverables
- Test case documentation
- Test scenarios covering all acceptance criteria
- Edge cases and negative test scenarios

## Acceptance Criteria
- [ ] All features in epic have test cases
- [ ] Test cases reviewed by team
- [ ] Test cases added to test management system

## Related Epic
[EPIC-KEY] [Epic Summary]
```

#### Task 2: Regression Testing
```
Issue Type: Task
Summary: [QA] Regression testing
Description:
## Purpose
Execute regression test suite to ensure no existing functionality is broken by changes in epic [EPIC-KEY]

## Test Scope
- Core functionality regression
- Integration points
- Critical user workflows

## Acceptance Criteria
- [ ] All regression tests executed
- [ ] No new regressions introduced
- [ ] Regression results documented

## Related Epic
[EPIC-KEY] [Epic Summary]
```

#### Task 3: Quality Review
```
Issue Type: Task
Summary: [QA] Quality review
Description:
## Purpose
Conduct quality review of implementation for epic [EPIC-KEY]: [Epic Summary]

## Review Areas
- Code quality and standards
- Test coverage adequacy
- Documentation completeness
- Performance implications

## Acceptance Criteria
- [ ] Quality review checklist completed
- [ ] Issues identified and documented
- [ ] Sign-off provided or blockers raised

## Related Epic
[EPIC-KEY] [Epic Summary]
```

#### Task 4: Test Execution
```
Issue Type: Test Execution
Summary: Test Execution For [EPIC-KEY]
Description:
## Purpose
Execute all test cases for epic [EPIC-KEY]: [Epic Summary]

## Test Execution Plan
- Execute all created test cases
- Log defects for any failures
- Track test execution progress
- Report test results

## Acceptance Criteria
- [ ] All test cases executed
- [ ] Test results documented
- [ ] Defects logged and tracked
- [ ] Test execution report provided

## Related Epic
[EPIC-KEY] [Epic Summary]
```

### 4. Common Fields for All Tasks

Apply these fields to every task:

```javascript
{
  "project": {
    "key": "DE"  // Extract from epic key
  },
  "issuetype": {
    "name": "Task"  // or "Test Execution" for task 4
  },
  "summary": "[Task summary from above]",
  "description": "[Task description from above]",
  "priority": {
    "name": "P3"
  },
  "labels": ["QA", "qa-task", epicKey],
  "customfield_10098": "DX-Platform-Pune",  // Team Name field
  "customfield_10286": "Manual Testing",     // Task Type field
  "customfield_10014": epicKey               // Epic Link field
}
```

### 5. Add Optional Fields (if provided)

If `--assignee` provided:
```javascript
"assignee": {
  "name": "assignee-username"
}
```

If `--sprint` provided:
```javascript
"customfield_sprint": "Sprint ID or Name"
```

### 6. Preview and Confirm

Before creating tasks, show user:

```markdown
## QA Tasks to Create for Epic DE-158728

**Epic:** Existing Platform API automation
**Team:** DX-Platform-Pune
**Priority:** P3
**Task Type:** Manual Testing

### Tasks to Create:
1. ✓ [QA] Test case creation
   - Type: Task
   - Assignee: [From --assignee or Unassigned]

2. ✓ [QA] Regression testing
   - Type: Task
   - Assignee: [From --assignee or Unassigned]

3. ✓ [QA] Quality review
   - Type: Task
   - Assignee: [From --assignee or Unassigned]

4. ✓ Test Execution For DE-158728
   - Type: Test Execution
   - Assignee: [From --assignee or Unassigned]

**Create these 4 tasks in JIRA?** (yes/no)
```

Wait for user confirmation.

### 7. Create Tasks in JIRA

If user confirms "yes":

For each task, use `mcp__atlassian__jira_create_issue`:

```javascript
await mcp__atlassian__jira_create_issue({
  "fields": {
    "project": { "key": "DE" },
    "issuetype": { "name": "Task" },
    "summary": "[QA] Test case creation",
    "description": "...",
    "priority": { "name": "P3" },
    "labels": ["QA", "qa-task", "DE-158728"],
    "customfield_10098": "DX-Platform-Pune",     // Team Name
    "customfield_10286": "Manual Testing",       // Task Type
    "customfield_10014": "DE-158728"             // Epic Link
  }
});
```

Track success/failure for each task.

### 8. Report Results

After creation:

```markdown
## ✅ QA Tasks Created Successfully

Created 4 tasks for epic DE-158728:

1. ✓ DE-159001: [QA] Test case creation
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159001

2. ✓ DE-159002: [QA] Regression testing
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159002

3. ✓ DE-159003: [QA] Quality review
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159003

4. ✓ DE-159004: Test Execution For DE-158728
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159004

**All tasks linked to epic:** DE-158728
**Team:** DX-Platform-Pune
**Priority:** P3
```

If any tasks fail:
```markdown
## ⚠️ Some Tasks Failed to Create

✓ Created: DE-159001, DE-159002
✗ Failed: Task 3 (Quality review) - Error: [error message]
✗ Failed: Task 4 (Test Execution) - Error: [error message]

**Action needed:** Please create failed tasks manually or retry.
```

## Important Rules

1. **Always fetch epic first** to validate it exists and get details
2. **Always preview tasks** before creating - don't create without confirmation
3. **Use exact field names** as specified:
   - Team Name: "DX-Platform-Pune"
   - Task Type: "Manual Testing"
   - Priority: "P3"
4. **Handle errors gracefully**:
   - If epic not found, explain and exit
   - If task creation fails, report which succeeded/failed
   - Provide retry instructions
5. **Replace placeholders**:
   - [EPIC-KEY] → actual epic key (DE-158728)
   - [Epic Summary] → actual epic title
6. **Test Execution** task has different issue type than other tasks

## Custom Field Mapping

**Field IDs configured for your JIRA instance:**

```javascript
const FIELD_MAPPINGS = {
  teamName: "customfield_10098",      // Team Name: DX-Platform-Pune
  taskType: "customfield_10286",      // Task Type: Manual Testing
  epicLink: "customfield_10014",      // Epic Link
  priority: "priority",               // System field: P3
  sprint: "customfield_10020",        // Sprint field (if using --sprint)
};
```

**JQL queries for reference:**
- Team: `cf[10098] = "DX-Platform-Pune"`
- Task Type: `cf[10286] = "Manual Testing"`
- Priority: `priority = "P3"`
- Epic Link: `cf[10014]`

## Error Handling

**Epic not found:**
```
Error: Epic DE-158728 not found or you don't have access.
Please check:
- Epic ID is correct
- You have permission to view this epic
- Epic exists in JIRA
```

**Permission error:**
```
Error: Cannot create tasks in project DE.
You may not have permission to create issues.
Contact your JIRA administrator.
```

**Field validation error:**
```
Error: Required field missing - [field name]
The custom field mapping may be incorrect.
Please update field IDs in the skill.
```

## Example Usage

### Basic Usage
```bash
/qa-task-creator DE-158728

Fetching epic DE-158728...
Epic: "Existing Platform API automation"

Will create 4 QA tasks...
[Shows preview]
Create these tasks? (yes/no): yes

✓ Created all 4 tasks!
```

### With Assignee
```bash
/qa-task-creator DE-158728 --assignee "Suyog Kumar"

Fetching epic DE-158728...
Will create 4 QA tasks assigned to Suyog Kumar...
[Shows preview]
Create these tasks? (yes/no): yes

✓ Created all 4 tasks assigned to Suyog Kumar!
```

### With Sprint and Assignee
```bash
/qa-task-creator DE-158728 --assignee "Suyog Kumar" --sprint "Sprint 42"

Fetching epic DE-158728...
Will create 4 QA tasks in Sprint 42, assigned to Suyog Kumar...
[Shows preview]
Create these tasks? (yes/no): yes

✓ Created all 4 tasks!
```

## Notes

- Tasks are created as separate issues, not subtasks
- All tasks are linked to parent epic via Epic Link field
- Team Name, Task Type, and Priority are hardcoded as specified
- You can extend with more runtime parameters if needed
- Consider adding to SKILLS.md for visibility
