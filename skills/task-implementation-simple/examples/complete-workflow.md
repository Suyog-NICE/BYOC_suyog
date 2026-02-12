# Complete Workflow Example

This document provides a detailed walkthrough of the task-implementation-simple workflow from start to finish, aligned with the [SKILL.md workflow steps](../SKILL.md#workflow-steps).

## Scenario

**User Request:**
"Implement a new API endpoint for user preferences using this workflow."

## Step 0: Setup Phase (Prerequisites)

**Agent Actions:**
1. ✅ Verify task directory exists (e.g., `tasks/user-preferences-api/`)
2. ✅ Read repository guidelines: `repos/platform-backend/CLAUDE.md`
3. ✅ Create `README.md` with task description
4. ✅ Create `STATUS.md` with initial plan

**Agent Response to User:**
```
I'll implement this using the task-implementation-simple workflow.

Setup completed:
- Task directory: tasks/user-preferences-api/
- Repository guidelines read: repos/platform-backend/CLAUDE.md
- README.md created with task description
- STATUS.md created with implementation plan

Starting iteration cycle (max 3 iterations)...
```

**STATUS.md (Initial):**
```markdown
# Implementation Plan: User Preferences API Endpoint

## Current Status: In Progress - Iteration 1

## Plan
1. [ ] Create GET /api/v1/users/{userId}/preferences endpoint
2. [ ] Implement business logic in preferencesService
3. [ ] Add error handling for invalid user IDs
4. [ ] Write unit tests (success + error cases)
5. [ ] Code review
6. [ ] Address review feedback if needed

## Iterations
### Iteration 1: Initial Implementation
Status: In progress
```

## Step 1: Developer Agent - Initial Implementation

**Task Tool Call:**
```xml
<invoke name="Task">
  <parameter name="subagent_type">developer</parameter>
  <parameter name="description">Implement user preferences API</parameter>
  <parameter name="prompt">Implement the following task: Create a new API endpoint for user preferences

Focus on:
- Simple, straightforward implementation
- Comprehensive test coverage
- Following existing patterns in the codebase

Specific requirements:
- Endpoint: GET /api/v1/users/{userId}/preferences
- Return user preference settings as JSON
- Include proper error handling for invalid user IDs
- Add unit tests for success and error cases

Do not mark this task as complete - this is iteration 1 of a code review cycle.</parameter>
</invoke>
```

**Developer Agent Output:**
```
I've implemented the user preferences endpoint:

Files created/modified:
- src/routes/preferences.ts (new endpoint handler)
- src/services/preferencesService.ts (business logic)
- tests/routes/preferences.test.ts (unit tests)

Implementation details:
- Created GET endpoint at /api/v1/users/:userId/preferences
- Validates userId parameter
- Returns 404 for non-existent users
- Returns 200 with JSON preferences object
- Added 5 unit tests covering success and error cases

The code follows existing patterns from the users endpoint.
```

**Orchestrating Agent Updates STATUS.md:**
```markdown
### Iteration 1: Initial Implementation
Status: Complete - sent for review
Developer output: Implemented endpoint with 5 unit tests
Files: preferences.ts, preferencesService.ts, preferences.test.ts
```

## Step 2: Code-Reviewer Agent - Review

**Task Tool Call:**
```xml
<invoke name="Task">
  <parameter name="subagent_type">code-reviewer</parameter>
  <parameter name="description">Review user preferences API</parameter>
  <parameter name="prompt">Review the implementation completed by the Developer agent.

Output format:
- If satisfactory: 'APPROVED: [brief summary of what works well]'
- If needs changes: 'CHANGES NEEDED: [numbered list with Issue/Why/Fix for each]'

Focus on real issues (bugs, missing tests, security), not nitpicks.

Review criteria:
- Code quality and maintainability
- Test coverage and edge cases
- Potential bugs or issues
- Security concerns
- Adherence to codebase patterns</parameter>
</invoke>
```

**Code-Reviewer Agent Output (subagent_type: code-reviewer):**
```
CHANGES NEEDED:

1. **Missing error handling for database failures**
   - Issue: preferencesService.ts doesn't handle database connection errors
   - Why: User would see 500 error with no helpful message
   - Fix: Add try-catch around database queries, return proper error response

2. **Incomplete test coverage**
   - Issue: No tests for database failure scenario
   - Why: Can't verify error handling works correctly
   - Fix: Add test case mocking database failure

3. **Inconsistent variable naming**
   - Issue: Using both `userId` and `user_id` in different files
   - Why: Breaks codebase convention (camelCase everywhere)
   - Fix: Change `user_id` to `userId` in preferencesService.ts line 23

All issues are fixable and not architectural. Continue to iteration 2.
```

**Orchestrating Agent Actions:**
- Checks output: No "APPROVED" string found → Continue to Step 3
- Updates STATUS.md with Code-Reviewer feedback

**STATUS.md Update:**
```markdown
### Iteration 1: Code Review
Status: Complete - changes needed
Code-Reviewer feedback:
1. Missing error handling for database failures
2. Incomplete test coverage (no database failure test)
3. Inconsistent variable naming (userId vs user_id)
Decision: Proceed to iteration 2 to address feedback
```

## Step 3: Developer Agent - Fix Issues (Iteration 2)

**Task Tool Call (with verbatim feedback):**
```xml
<invoke name="Task">
  <parameter name="subagent_type">developer</parameter>
  <parameter name="description">Fix Code-Reviewer issues</parameter>
  <parameter name="prompt">Fix issues from Code-Reviewer (Iteration 2/3):

CHANGES NEEDED:

1. **Missing error handling for database failures**
   - Issue: preferencesService.ts doesn't handle database connection errors
   - Why: User would see 500 error with no helpful message
   - Fix: Add try-catch around database queries, return proper error response

2. **Incomplete test coverage**
   - Issue: No tests for database failure scenario
   - Why: Can't verify error handling works correctly
   - Fix: Add test case mocking database failure

3. **Inconsistent variable naming**
   - Issue: Using both `userId` and `user_id` in different files
   - Why: Breaks codebase convention (camelCase everywhere)
   - Fix: Change `user_id` to `userId` in preferencesService.ts line 23

Fix all identified issues while maintaining the implementation's core functionality.
After fixing, update STATUS.md with changes made.</parameter>
</invoke>
```

**Developer Agent Output:**
```
I've addressed all Code-Reviewer feedback:

Changes made:
1. ✅ Added try-catch error handling in preferencesService.ts
   - Catches database errors
   - Returns { error: "Database unavailable", status: 503 }

2. ✅ Added test for database failure scenario
   - Test: "should return 503 when database is unavailable"
   - Mocks database connection failure

3. ✅ Fixed variable naming inconsistency
   - Changed `user_id` to `userId` in preferencesService.ts:23
   - Now consistent with codebase camelCase convention

All tests pass (6 total). Ready for re-review.

STATUS.md updated with iteration 2 changes.
```

**STATUS.md Update:**
```markdown
### Iteration 2: Fix Issues
Status: Complete - sent for re-review
Changes applied:
- Added database error handling with 503 response
- Added database failure test case (6 tests total)
- Fixed variable naming: user_id → userId
```

## Step 2 (Again): Code-Reviewer Agent - Re-Review

**Task Tool Call:**
```xml
<invoke name="Task">
  <parameter name="subagent_type">code-reviewer</parameter>
  <parameter name="description">Re-review after fixes</parameter>
  <parameter name="prompt">Review the updated implementation after Developer addressed previous feedback.

Output format:
- If satisfactory: 'APPROVED: [brief summary of what works well]'
- If needs changes: 'CHANGES NEEDED: [numbered list with Issue/Why/Fix for each]'

Focus on real issues (bugs, missing tests, security), not nitpicks.</parameter>
</invoke>
```

**Code-Reviewer Agent Output:**
```
APPROVED: Implementation looks good.

All previous issues have been properly addressed:
- Error handling is comprehensive and user-friendly
- Test coverage now includes edge cases (6 tests total)
- Variable naming is consistent with codebase standards

The implementation follows best practices and is ready for deployment.
```

**Orchestrating Agent Actions:**
- Checks output: "APPROVED" string found → Go to Step 4 (Terminate)

## Step 4: Terminate - Present Summary

**STATUS.md Final Update:**
```markdown
### Iteration 2: Final Code Review
Status: APPROVED ✅
Code-Reviewer verdict: Implementation looks good
All issues addressed, ready for deployment

## Summary
Total iterations: 2 (max 3)
Final status: APPROVED by Code-Reviewer
Files changed: 3 (preferences.ts, preferencesService.ts, preferences.test.ts)
Test results: 6/6 tests passing
```

**Agent Presents Summary to User:**
```
✅ Implementation completed successfully after 2 iterations!

Summary:
- **Iteration 1**: Initial implementation → Code-Reviewer found 3 issues
  - Missing error handling for database failures
  - Incomplete test coverage (no database failure test)
  - Inconsistent variable naming (userId vs user_id)

- **Iteration 2**: Fixed all issues → Code-Reviewer APPROVED ✅
  - Added try-catch with 503 error response
  - Added database failure test case
  - Fixed variable naming consistency

**Files Changed:**
- src/routes/preferences.ts (new)
- src/services/preferencesService.ts (new)
- tests/routes/preferences.test.ts (new)

**Test Results:** All 6 tests passing

**Code-Reviewer Final Verdict:** APPROVED - Implementation follows best practices and is ready for deployment.
```

**AskUserQuestion for Next Steps:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "Implementation completed with Code-Reviewer approval. What would you like to do next?",
    "header": "Next Steps",
    "multiSelect": false,
    "options": [
      {
        "label": "Create pull request",
        "description": "Generate PR with implementation summary"
      },
      {
        "label": "Manual review first",
        "description": "Review the code yourself before PR"
      },
      {
        "label": "Continue refining",
        "description": "Run another iteration (optional since approved)"
      }
    ]
  }]</parameter>
</invoke>
```

## Alternative Outcome: Max Iterations Without Approval

If Code-Reviewer doesn't approve after 3 iterations:

**STATUS.md:**
```markdown
## Summary
Total iterations: 3 (maximum reached)
Final status: NOT APPROVED - requires user decision
Remaining issues: Performance optimization suggestions (non-blocking)
```

**Agent to User:**
```
⚠️ Reached maximum 3 iterations without full approval.

Summary:
- **Iteration 1**: Found 3 issues (error handling, tests, naming)
- **Iteration 2**: Fixed initial issues → Code-Reviewer found 2 new issues (validation logic, docs)
- **Iteration 3**: Fixed validation → Code-Reviewer suggests optimizations (performance)

**Current State:**
- Core functionality works correctly
- All 8 tests pass
- Code-Reviewer suggests performance optimizations (caching preferences)

**Code-Reviewer's Final Feedback:**
"Implementation is functional but could be optimized. Consider caching preferences to reduce database calls."

What would you like to do next?
```

**AskUserQuestion with different context:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "Max iterations (3) reached. Code-Reviewer suggests optimizations but implementation is functional. How should we proceed?",
    "header": "Decision",
    "multiSelect": false,
    "options": [
      {
        "label": "Accept as-is",
        "description": "Core functionality works, create PR with current state"
      },
      {
        "label": "Manual optimization",
        "description": "You'll handle performance improvements yourself"
      },
      {
        "label": "Relax standards",
        "description": "Re-run Code-Reviewer with less strict criteria"
      }
    ]
  }]</parameter>
</invoke>
```

## Key Workflow Principles

1. **Verbatim Feedback**: Always paste Code-Reviewer feedback exactly into Developer prompts
2. **STATUS.md Tracking**: Update after each iteration with progress and decisions
3. **Iteration Counting**: Explicitly state "Iteration N/3" in all prompts
4. **Approval Detection**: Check for exact string "APPROVED" in Code-Reviewer output
5. **User Decision Points**: Present clear options via AskUserQuestion at termination
6. **Subagent Clarity**: Developer uses "developer" type, Code-Reviewer uses "code-reviewer" type

## See Also

- [Edge Cases Guide](edge-cases-dialogue.md) - Handling stale loops, unclear tasks, architecture issues
- [Best Practices Checklist](best-practices-checklist.md) - Quick reference for orchestrating agents
- [Main SKILL.md](../SKILL.md) - Complete workflow specification
