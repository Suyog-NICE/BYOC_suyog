---
name: "JIRA Test Case Generator"
description: "Generate comprehensive test cases in JIRA from an epic with proper structure and acceptance criteria"
when_to_use: "When user requests generating test cases for an epic or provides an epic ID with /jira-test-case-generator command"
allowed-tools: "mcp__atlassian__jira_get_issue, mcp__atlassian__jira_create_issue, AskUserQuestion, Read"
---

# JIRA Test Case Generator

## Purpose
Analyzes a JIRA epic and automatically generates detailed test case stories/tasks in JIRA with comprehensive test scenarios, steps, and expected results.

## Usage
```bash
/jira-test-case-generator DE-158728
/jira-test-case-generator https://nice-ce-cxone-prod.atlassian.net/browse/DE-158728
```

## Instructions

When invoked with an epic ID or URL:

### 1. Fetch Epic Details
- Extract epic ID from URL if needed (e.g., DE-158728)
- Use `mcp__atlassian__jira_get_issue` to fetch epic details
- Read epic description, acceptance criteria, and requirements
- Get all linked stories/subtasks using `mcp__atlassian__jira_search` with JQL: `"Epic Link" = DE-XXXXX`

### 2. Analyze Requirements
- Identify all features/functionality described in epic
- List user workflows and use cases
- Identify integration points and dependencies
- Note any edge cases or constraints mentioned

### 3. Generate Test Scenarios
For each feature/workflow, create test scenarios covering:
- **Happy Path** - Normal flow with valid inputs
- **Edge Cases** - Boundary conditions, limits, empty states
- **Negative Cases** - Invalid inputs, error handling
- **Integration** - Cross-feature interactions
- **Permissions** - Different user roles/permissions
- **Performance** - Load/stress scenarios if applicable

### 4. Create JIRA Test Cases
For each test scenario, create a JIRA story/task with:

**Title Format:** `[TEST] <Feature> - <Scenario Type>`
Example: `[TEST] Agent to Agent Messaging - Verify includeInternal filter`

**Description Template:**
```markdown
## Test Scenario
Brief description of what this test validates

## Preconditions
- List of setup requirements
- Data needed
- Configuration needed

## Test Steps
1. Step-by-step instructions
2. Each step should be clear and actionable
3. Include expected data and actions

## Expected Results
- What should happen after each step
- Final expected outcome

## Test Data
- Specific test data needed
- User accounts required
- Configuration values

## Related Epic
Epic: [Link to epic]

## Test Type
- [ ] Functional
- [ ] Integration
- [ ] Regression
- [ ] Edge Case
- [ ] Negative Test
```

**JIRA Fields:**
- Issue Type: Story or Task (based on project configuration)
- Summary: Test case title
- Description: Full test case details in format above
- Epic Link: Link to source epic
- Labels: Add `test-case`, `automated` or `manual`, epic key
- Priority: Inherit from epic or set based on scenario criticality
- Components: Inherit from epic if available

### 5. Create Test Cases in JIRA
Use `mcp__atlassian__jira_create_issue` for each test case:

```javascript
{
  "project": "DE",  // Extract from epic key
  "summary": "[TEST] Feature - Scenario",
  "description": "Full test case description...",
  "issuetype": "Story",  // or "Task" based on project
  "priority": "Medium",
  "labels": ["test-case", "automated", "DE-158728"],
  "customfield_xxxxx": "DE-158728"  // Epic Link field
}
```

### 6. Provide Summary Report
After creating test cases, provide:
```markdown
## Test Cases Generated for Epic [DE-XXXXX]

### Summary
- Total test cases created: X
- Happy path scenarios: X
- Edge cases: X
- Negative tests: X
- Integration tests: X

### Created Test Cases
1. [DE-XXXXX] [TEST] Feature 1 - Happy Path
2. [DE-XXXXX] [TEST] Feature 1 - Edge Case: Empty Input
3. [DE-XXXXX] [TEST] Feature 2 - Negative: Invalid Token
...

### Coverage Analysis
✅ Covered Features:
- Feature 1 (3 test cases)
- Feature 2 (2 test cases)

⚠️ Needs Manual Review:
- Complex integration scenario X
- Performance testing for Y

### Next Steps
- Review test cases in JIRA
- Assign to QA team
- Add to sprint backlog
```

## Important Rules

1. **Always ask for confirmation** before creating test cases in JIRA
   - Show the user what test cases will be created
   - Wait for approval
   - Then create in batch

2. **Test case quality:**
   - Each test case should be independently executable
   - Steps should be clear enough for any QA to follow
   - Include specific expected results, not vague "should work"

3. **Avoid duplication:**
   - Check if similar test cases already exist
   - Group related scenarios into single test case when appropriate

4. **Prioritize based on risk:**
   - High priority: Core functionality, user-facing features
   - Medium: Integration points, edge cases
   - Low: Nice-to-have scenarios

5. **Consider test type:**
   - Tag automated vs manual appropriately
   - API tests vs UI tests
   - Unit vs integration vs E2E

## Example Output

```markdown
I've analyzed Epic DE-158728 "Existing Platform API automation" and identified these test scenarios:

### Proposed Test Cases (8 total):

#### Happy Path Tests (3)
1. **[TEST] Agent to Agent - Verify includeInternal=true shows internal contacts**
   - Verify when user is participant, internal contacts appear with includeInternal=true

2. **[TEST] Agent to Agent - Verify includeInternal=false hides internal contacts**
   - Verify when user is participant, internal contacts hidden with includeInternal=false

3. **[TEST] Contact Detail API - Verify participant access**
   - Verify participants can access contact details via /contacts/{id}/detail

#### Edge Cases (3)
4. **[TEST] Agent to Agent - Non-participant with includeInternal=true**
   - Verify non-participants see empty list even with includeInternal=true

5. **[TEST] Contact Detail API - Non-participant returns 403**
   - Verify non-participants get 403 when accessing contact details

6. **[TEST] Message Listing - Pagination with internal contacts**
   - Verify pagination works correctly when filtering internal contacts

#### Negative Tests (2)
7. **[TEST] Agent to Agent - Invalid channel ID returns 400**
   - Verify proper error when using non-existent channel

8. **[TEST] Contact Detail API - Malformed contact ID returns 400**
   - Verify validation error for invalid contact ID format

Would you like me to create these 8 test cases in JIRA? (yes/no)
```

## Error Handling

If epic fetch fails:
- Verify epic ID format
- Check MCP connection to Atlassian
- Suggest user try with direct epic ID

If test case creation fails:
- Report which test cases succeeded/failed
- Provide manual creation instructions for failed cases
- Save generated test case content for manual entry

## Notes

- Test case field IDs may vary by JIRA project - adjust customfield mappings as needed
- Epic Link field is typically `customfield_10014` but verify for your instance
- Some projects may require additional mandatory fields
