# QA Task Creator - Reference Documentation

Complete reference for task templates, field mappings, error scenarios, and troubleshooting.

## Table of Contents
1. [Complete Task Templates](#complete-task-templates)
2. [Field Mappings & JQL](#field-mappings--jql)
3. [Error Scenarios](#error-scenarios)
4. [Verbose Examples](#verbose-examples)
5. [Troubleshooting Guide](#troubleshooting-guide)

---

## Complete Task Templates

### Task 1: Test Case Creation

```markdown
Issue Type: Task
Summary: [QA] Test case creation for [EPIC-KEY]

Description:
## Purpose
Create comprehensive test cases for epic [EPIC-KEY]: [Epic Summary]

## Epic Context
**Epic Link:** https://nice-ce-cxone-prod.atlassian.net/browse/[EPIC-KEY]

**Acceptance Criteria from Epic:**
[ACCEPTANCE-CRITERIA]

**Related Stories:**
[RELATED-STORIES]

## Deliverables
- Test case documentation covering all acceptance criteria
- Test scenarios for each user story
- Edge cases and negative test scenarios
- Boundary value testing scenarios

## Acceptance Criteria
- [ ] Test cases cover all epic acceptance criteria
- [ ] Each related story has associated test cases
- [ ] Edge cases and negative scenarios documented
- [ ] Test cases reviewed by team
- [ ] Test cases added to test management system

## Related Epic
[EPIC-KEY] [Epic Summary]
```

### Task 2: Regression Testing

```markdown
Issue Type: Task
Summary: [QA] Regression testing for [EPIC-KEY]

Description:
## Purpose
Execute regression test suite to ensure no existing functionality is broken by changes in epic [EPIC-KEY]: [Epic Summary]

## Epic Context
**Epic Link:** https://nice-ce-cxone-prod.atlassian.net/browse/[EPIC-KEY]

**Related Stories to Verify:**
[RELATED-STORIES]

## Test Scope
- Core functionality regression
- Integration points affected by epic changes
- Critical user workflows
- API endpoints (if applicable)
- Database operations
- UI/UX regression (if applicable)

## Acceptance Criteria
- [ ] All regression tests executed successfully
- [ ] No new regressions introduced
- [ ] Regression results documented with pass/fail status
- [ ] Any failed tests have associated defects logged
- [ ] Test execution report shared with team

## Related Epic
[EPIC-KEY] [Epic Summary]
```

### Task 3: Quality Review

```markdown
Issue Type: Task
Summary: [QA] Quality review for [EPIC-KEY]

Description:
## Purpose
Conduct comprehensive quality review of implementation for epic [EPIC-KEY]: [Epic Summary]

## Epic Context
**Epic Link:** https://nice-ce-cxone-prod.atlassian.net/browse/[EPIC-KEY]

**Stories Under Review:**
[RELATED-STORIES]

## Review Areas
- **Code Quality:** Adherence to coding standards, maintainability
- **Test Coverage:** Unit, integration, and E2E test adequacy
- **Documentation:** API docs, user guides, technical documentation
- **Performance:** Load time, response time, resource utilization
- **Security:** Vulnerability assessment, data protection
- **Accessibility:** WCAG compliance (if UI changes)

## Acceptance Criteria
- [ ] Quality review checklist completed for each story
- [ ] Code review findings documented
- [ ] Test coverage metrics reviewed (target: >80%)
- [ ] Performance benchmarks verified
- [ ] Security assessment completed
- [ ] Issues identified and logged in JIRA
- [ ] Sign-off provided or blockers raised

## Related Epic
[EPIC-KEY] [Epic Summary]
```

### Task 4: Test Execution

```markdown
Issue Type: Test Execution (fallback to Task if not available)
Summary: Test Execution for [EPIC-KEY]

Description:
## Purpose
Execute all test cases for epic [EPIC-KEY]: [Epic Summary]

## Epic Context
**Epic Link:** https://nice-ce-cxone-prod.atlassian.net/browse/[EPIC-KEY]

**Stories to Test:**
[RELATED-STORIES]

**Test Environment:** [To be determined based on epic scope]
**Test Data:** [To be prepared before execution]

## Test Execution Plan
1. **Pre-requisites:**
   - [ ] Test environment setup and validated
   - [ ] Test data prepared
   - [ ] Test cases reviewed and approved

2. **Execution:**
   - Execute all functional test cases
   - Execute regression test suite
   - Execute integration test scenarios
   - Execute negative/edge case tests
   
3. **Defect Management:**
   - Log defects with severity/priority
   - Link defects to failed test cases
   - Track defect resolution

4. **Reporting:**
   - Daily test execution status updates
   - Final test execution summary report

## Acceptance Criteria
- [ ] All test cases executed (100% coverage)
- [ ] Test results documented with pass/fail/blocked status
- [ ] Pass rate >= 95% (or threshold defined by team)
- [ ] All defects logged with proper details
- [ ] Defects prioritized and assigned
- [ ] Test execution report provided with metrics
- [ ] Sign-off obtained from QA lead

## Related Epic
[EPIC-KEY] [Epic Summary]
```

---

## Field Mappings & JQL

### Custom Field IDs

```javascript
const FIELD_MAPPINGS = {
  teamName: "customfield_10098",      // Team Name: "DX-Platform-Pune"
  taskType: "customfield_10286",      // Task Type: "Manual Testing"
  epicLink: "customfield_10014",      // Epic Link
  sprint: "customfield_10020",        // Sprint (requires sprint ID integer)
  priority: "priority",               // System field: "P3"
  assignee: "assignee",               // System field (requires accountId)
  fixVersions: "fixVersions"          // System field (array of objects)
};
```

### JQL Query Examples

**Find tasks by team:**
```jql
cf[10098] = "DX-Platform-Pune"
```

**Find tasks by task type:**
```jql
cf[10286] = "Manual Testing"
```

**Find tasks for epic:**
```jql
cf[10014] = "DE-158728"
```

**Find tasks in sprint:**
```jql
sprint = 123
```

**Find user's issues (for assignee lookup):**
```jql
assignee ~ "Suyog Kumar" OR displayName ~ "Suyog Kumar"
```

**Find open sprints (for sprint resolution):**
```jql
sprint in openSprints() AND project = DE
```

**Find related stories under epic:**
```jql
"Epic Link" = DE-158728 AND issuetype in (Story, Task)
```

### JIRA API Field Formats

**Assignee field:**
```json
{
  "assignee": {
    "accountId": "5f8a9b1234567890abcdef12"
  }
}
```
❌ Don't use: `{ "name": "Display Name" }` (deprecated)

**Sprint field:**
```json
{
  "customfield_10020": 123
}
```
❌ Don't use: sprint name string (must be ID)

**Fix Versions field:**
```json
{
  "fixVersions": [
    { "name": "2024.1" }
  ]
}
```

**Epic Link field:**
```json
{
  "customfield_10014": "DE-158728"
}
```

---

## Error Scenarios

### Epic Not Found
**Error:** `Issue does not exist or you do not have permission to see it.`

**Causes:**
- Incorrect epic ID format
- Epic doesn't exist in JIRA
- User doesn't have view permission
- Wrong JIRA instance/project

**Solution:**
- Verify epic ID: `DE-XXXXX` format
- Check permissions in JIRA
- Try accessing epic URL directly in browser

### Assignee Resolution Failed
**Warning:** `User "Suyog Kumar" not found in JIRA`

**Causes:**
- User doesn't exist
- Wrong display name spelling
- User not in project
- User deactivated

**Solution:**
- Check exact display name in JIRA
- Use account ID directly if known
- Leave unassigned and assign manually later

### Sprint Resolution Failed
**Warning:** `Sprint "Sprint 42" not found in project DE`

**Causes:**
- Sprint doesn't exist
- Sprint name spelling incorrect
- Sprint in different project
- Sprint completed/archived

**Solution:**
- Verify sprint name in JIRA board
- Check sprint is active or future sprint
- Use sprint ID directly if known
- Leave unassigned to sprint and add manually

### Permission Denied
**Error:** `You do not have permission to create issues in this project.`

**Causes:**
- User lacks "Create Issues" permission
- Project locked or archived
- User not in correct project role

**Solution:**
- Contact JIRA admin for permissions
- Verify user is in project team
- Check project settings

### Field Validation Failed
**Error:** `Field 'customfield_10098' is required.`

**Causes:**
- Custom field ID incorrect
- Field mapping changed in JIRA
- Required field missing

**Solution:**
- Verify field ID in JIRA admin
- Update SKILL.md with correct field ID
- Check field is available in issue create screen

### Issue Type Not Available
**Info:** `'Test Execution' issue type not available in project DE`

**Causes:**
- Issue type not configured for project
- Issue type name changed
- Restricted to certain projects

**Solution:**
- Automatic fallback to "Task" type
- No action needed (handled automatically)
- Verify in JIRA admin if persistent

### Rate Limiting
**Error:** `Rate limit exceeded. Too many requests.`

**Causes:**
- Too many API calls in short time
- JIRA API rate limit reached
- Concurrent batch operations

**Solution:**
- Wait 5-10 seconds before retry
- Reduce batch size
- Use --dry-run first to validate
- Implement exponential backoff

---

## Verbose Examples

### Example 1: Basic Usage - Full Output

**Command:**
```bash
/qa-task-creator DE-158728
```

**Output:**
```
Fetching epic DE-158728...
✓ Epic found: "Existing Platform API automation"

Gathering context...
✓ Found 3 related stories:
  - DE-158730: Implement includeInternal parameter
  - DE-158731: Add contact detail endpoint
  - DE-158732: Update message listing logic

Preparing task descriptions...
✓ Test Case Creation task
✓ Regression Testing task
✓ Quality Review task
✓ Test Execution task

## QA Tasks Preview

**Epic:** DE-158728 - Existing Platform API automation
**Configuration:**
- Team: DX-Platform-Pune
- Priority: P3
- Task Type: Manual Testing
- Assignee: Unassigned
- Sprint: None
- Fix Version: None

**Tasks to Create:**
1. ✅ [QA] Test case creation for DE-158728
   Type: Task
2. ✅ [QA] Regression testing for DE-158728
   Type: Task
3. ✅ [QA] Quality review for DE-158728
   Type: Task
4. ✅ Test Execution for DE-158728
   Type: Test Execution (will fallback to Task if not available)

**Total:** 4 tasks for 1 epic

Create these 4 tasks in JIRA? (yes/no): yes

Creating tasks...
✓ Created DE-159001: [QA] Test case creation for DE-158728
✓ Created DE-159002: [QA] Regression testing for DE-158728
✓ Created DE-159003: [QA] Quality review for DE-158728
✓ Created DE-159004: Test Execution for DE-158728
  ℹ️ Created as 'Task' (Test Execution type not available)

## ✅ QA Tasks Created Successfully

Created 4 tasks for epic DE-158728:

1. ✅ DE-159001: [QA] Test case creation for DE-158728
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159001

2. ✅ DE-159002: [QA] Regression testing for DE-158728
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159002

3. ✅ DE-159003: [QA] Quality review for DE-158728
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159003

4. ✅ DE-159004: Test Execution for DE-158728
   🔗 https://nice-ce-cxone-prod.atlassian.net/browse/DE-159004

**Summary:**
- Total Epics: 1
- Total Tasks: 4
- Success Rate: 100%
- Team: DX-Platform-Pune
- Priority: P3
```

### Example 2: With All Options - Full Output

**Command:**
```bash
/qa-task-creator DE-158728 --assignee "Suyog Kumar" --sprint "Sprint 42" --fix-version "2024.1"
```

**Output:**
```
Resolving parameters...

Resolving assignee "Suyog Kumar"...
Searching JIRA users...
✓ Found: Suyog Kumar
  Account ID: 5f8a9b1234567890abcdef12
  Email: suyog.kumar@company.com

Resolving sprint "Sprint 42"...
Searching active sprints...
✓ Found: Sprint 42
  Sprint ID: 123
  State: active
  Start: 2026-04-07
  End: 2026-04-20

Fix version: 2024.1 (no resolution needed)

Fetching epic DE-158728...
✓ Epic found: "Existing Platform API automation"
✓ Project: DE
✓ Status: In Progress

Gathering context...
Searching related stories...
✓ Found 3 stories under epic

Preparing task descriptions...
✓ All 4 task descriptions ready

## QA Tasks Preview

**Epic:** DE-158728 - Existing Platform API automation
**Configuration:**
- Team: DX-Platform-Pune
- Priority: P3
- Task Type: Manual Testing
- Assignee: Suyog Kumar (account ID: 5f8a9b...)
- Sprint: Sprint 42 (sprint ID: 123)
- Fix Version: 2024.1

**Tasks to Create:**
1-4. [Same as Example 1]

Create these 4 tasks in JIRA? (yes/no): yes

Creating tasks...
[Same creation flow as Example 1, but with assignee, sprint, and fix version applied]

✅ All 4 tasks created with assignee, sprint, and fix version!
```

### Example 3: Batch Processing - Full Output

**Command:**
```bash
/qa-task-creator DE-158728 DE-158729 DE-158730
```

**Output:**
```
Processing 3 epics...

Epic 1/3: DE-158728
✓ "Existing Platform API automation" (3 stories)

Epic 2/3: DE-158729
✓ "New authentication flow" (5 stories)

Epic 3/3: DE-158730
✓ "Performance optimization" (2 stories)

## QA Tasks Preview

### Epic 1: DE-158728 - Existing Platform API automation
[4 tasks listed]

### Epic 2: DE-158729 - New authentication flow
[4 tasks listed]

### Epic 3: DE-158730 - Performance optimization
[4 tasks listed]

---

**Total:** 12 tasks (4 × 3 epics)

Create these 12 tasks in JIRA? (yes/no): yes

Creating tasks for epic 1/3...
✓ 4/4 tasks created

Creating tasks for epic 2/3...
✓ 4/4 tasks created

Creating tasks for epic 3/3...
✓ 4/4 tasks created

## ✅ Batch Creation Complete

**Summary:**
- Epics Processed: 3
- Total Tasks Created: 12
- Success Rate: 100%

[Links to all 12 tasks displayed]
```

---

## Troubleshooting Guide

### Problem: Assignee not resolving

**Symptoms:**
- Warning: "User not found"
- Tasks created unassigned

**Diagnosis:**
```bash
# Test JQL search manually
jql: assignee ~ "Suyog Kumar" OR displayName ~ "Suyog Kumar"
```

**Solutions:**
1. Check exact spelling of display name in JIRA profile
2. Try with email: `assignee ~ "suyog.kumar@company.com"`
3. Get account ID from JIRA and use directly
4. Create tasks unassigned, assign manually after

### Problem: Sprint not resolving

**Symptoms:**
- Warning: "Sprint not found"
- Tasks created without sprint

**Diagnosis:**
```bash
# Check sprint exists
jql: sprint in openSprints() AND project = DE

# Check sprint name
# In JIRA board, verify exact spelling including spaces/numbers
```

**Solutions:**
1. Verify sprint is active or future sprint
2. Check sprint name matches exactly (case-sensitive)
3. Use sprint ID directly if known: `customfield_10020: 123`
4. Add to sprint manually after task creation

### Problem: Epic Link not working

**Symptoms:**
- Tasks created but not linked to epic
- Epic field empty in tasks

**Diagnosis:**
```bash
# Verify epic link field ID
# JIRA Admin → Issues → Custom Fields → "Epic Link"
# Should be customfield_10014
```

**Solutions:**
1. Verify field ID in JIRA admin
2. Update SKILL.md with correct field ID
3. Check field is in task create screen
4. Link manually using JIRA UI

### Problem: Test Execution type always falls back

**Symptoms:**
- All task 4s created as "Task" type
- Note about fallback in output

**Diagnosis:**
```bash
# Check issue types available
# JIRA Admin → Issues → Issue Types → Project schemes
```

**Solutions:**
1. This is expected behavior if "Test Execution" type not configured
2. Add "Test Execution" issue type to project scheme
3. Or accept "Task" type fallback (functionally equivalent)

### Problem: Performance issues with large batches

**Symptoms:**
- Slow execution
- Timeouts
- Rate limit errors

**Solutions:**
1. Reduce batch size (process 3-5 epics at a time)
2. Use --dry-run first to validate
3. Add delays between API calls
4. Process during off-peak hours

---

## Additional Resources

- **JIRA API Documentation:** https://developer.atlassian.com/cloud/jira/platform/rest/v3/
- **JQL Reference:** https://support.atlassian.com/jira-service-management-cloud/docs/use-advanced-search-with-jira-query-language-jql/
- **Custom Fields Guide:** https://support.atlassian.com/jira-cloud-administration/docs/edit-a-custom-field/

---

**Last Updated:** 2026-04-13  
**Version:** 2.0
