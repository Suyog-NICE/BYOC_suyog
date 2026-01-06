# Complete Workflow Example

This document provides a detailed walkthrough of the task-implementation-simple workflow from start to finish.

## Scenario

**User Request:**
"Implement a new API endpoint for user preferences using this workflow."

## Setup Phase

**Agent Response:**
```
I'll implement this using the task-implementation-simple workflow with automated review.

Creating TODO list:
- Iteration 1: Developer implementation
- Iteration 1: Code review
- Iteration 2: Fix issues (if needed)
- Iteration 2: Code review
- Iteration 3: Final fixes (if needed)
- Iteration 3: Final review
- Request user input

Launching Developer agent for initial implementation...
```

## Iteration 1: Initial Implementation

**Developer Agent Prompt (Full):**
```markdown
Implement the following task: Create a new API endpoint for user preferences

Focus on:
- Simple, straightforward implementation
- Test coverage for all changes
- Following existing patterns in the codebase

Specific requirements:
- Endpoint: GET /api/v1/users/{userId}/preferences
- Return user preference settings as JSON
- Include proper error handling for invalid user IDs
- Add unit tests for success and error cases

Do not mark this task as complete - return your implementation for review.
```

**Sample Developer Output:**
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

**Code-Reviewer Agent Prompt (Full):**
```markdown
Review the implementation completed by the Developer agent.

Provide specific, actionable feedback on:
- Code quality and maintainability
- Test coverage and edge cases
- Potential bugs or issues
- Adherence to codebase patterns

Output format:
- If approved: 'APPROVED: Implementation looks good.'
- If needs changes: 'CHANGES NEEDED:' followed by numbered list of specific issues

Be thorough but practical - focus on real issues, not nitpicks.
```

**Sample Code-Reviewer Feedback:**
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

## Iteration 2: Addressing Feedback

**Developer Agent Prompt with Feedback:**
```markdown
Address the following code review feedback (Iteration 2 of 3):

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
Do not mark as complete - return for another review.
```

**Sample Developer Fix Output:**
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

All tests pass. Ready for re-review.
```

**Code-Reviewer Re-Review:**
```
APPROVED: Implementation looks good.

All previous issues have been properly addressed:
- Error handling is comprehensive and user-friendly
- Test coverage now includes edge cases
- Variable naming is consistent with codebase standards

The implementation follows best practices and is ready for deployment.
```

## Final Summary Presentation

**Agent to User:**
```
✅ Implementation completed successfully after 2 iterations!

Summary:
- **Iteration 1**: Initial implementation, Code-Reviewer found 3 issues
  - Missing error handling for database failures
  - Incomplete test coverage (no database failure test)
  - Inconsistent variable naming (userId vs user_id)

- **Iteration 2**: Fixed all issues, Code-Reviewer APPROVED
  - Added try-catch with 503 error response
  - Added database failure test case
  - Fixed variable naming consistency

**Files Changed:**
- src/routes/preferences.ts (new)
- src/services/preferencesService.ts (new)
- tests/routes/preferences.test.ts (new)

**Test Results:** All 6 tests passing

The implementation is ready. What would you like to do next?
```

**AskUserQuestion Options Template:**
```markdown
AskUserQuestion(
  questions: [{
    question: "The implementation has completed 2 iterations. Code-Reviewer status: APPROVED. Would you like to continue, review manually, or deploy?",
    header: "Next Steps",
    multiSelect: false,
    options: [
      {
        label: "Continue iteration",
        description: "Run another developer-review cycle (optional since APPROVED)"
      },
      {
        label: "Manual review",
        description: "Review the code yourself before proceeding"
      },
      {
        label: "Deploy/Complete",
        description: "Accept implementation and create PR"
      }
    ]
  }]
)
```

## Alternative Outcome: Max Iterations Reached

If after 3 iterations, Code-Reviewer still hasn't approved:

```
⚠️ Implementation reached maximum 3 iterations without approval.

Summary:
- **Iteration 1**: Found 3 issues (error handling, tests, naming)
- **Iteration 2**: Fixed initial issues, Code-Reviewer found 2 new issues (validation logic, documentation)
- **Iteration 3**: Fixed validation, Code-Reviewer still wants improvements (performance optimization)

**Current State:**
- Core functionality is working
- All tests pass
- Code-Reviewer suggests performance optimizations (not blockers)

**Code-Reviewer's Final Feedback:**
"Implementation is functional but could be optimized. Consider caching preferences to reduce database calls."

What would you like to do next?
[Present same AskUserQuestion options, but note that approval wasn't reached]
```

## Key Takeaways

1. **Verbatim Feedback**: Always paste Code-Reviewer feedback exactly as received into Developer prompts
2. **Iteration Tracking**: Explicitly state "Iteration N of 3" in prompts and TODO updates
3. **Summary Quality**: Final summary should include all iterations, specific issues found/fixed, and Code-Reviewer verdict
4. **User Options**: Always present clear next steps via AskUserQuestion at termination
5. **Status Recognition**: Check for exact string "APPROVED" in Code-Reviewer output to detect success
