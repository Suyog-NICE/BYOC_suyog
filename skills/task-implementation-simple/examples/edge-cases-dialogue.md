# Edge Case Handling

This document provides detailed guidance for handling unusual situations during the task-implementation-simple workflow. All examples align with the [main workflow](../SKILL.md#workflow-steps).

## 1. Unclear Task Description

**Detection Criteria:**
- Task lacks acceptance criteria or clear requirements
- Missing technical constraints (APIs, libraries, architecture)
- Ambiguous requirements or conflicting information
- No clear definition of "done"

**When to Detect:** During Step 0 (Setup Phase - Prerequisites)

**Action - Ask User for Clarification:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "The task description needs clarification before I can start implementation. What are the specific requirements?",
    "header": "Clarification",
    "multiSelect": false,
    "options": [
      {
        "label": "Provide details now",
        "description": "I'll specify acceptance criteria and constraints"
      },
      {
        "label": "Share design doc",
        "description": "I have a document with full requirements"
      },
      {
        "label": "Start with basics",
        "description": "Implement minimal version, we'll iterate"
      }
    ]
  }]</parameter>
</invoke>
```

**After User Response:**
- If "Provide details": Wait for detailed requirements, document in README.md, then proceed with Step 1
- If "Share design doc": Read document, extract requirements, confirm understanding, document in README.md, proceed
- If "Start with basics": Document minimal scope in README.md and STATUS.md, proceed with best-effort implementation

**Resume:** Once clarified, complete Step 0 setup and proceed with Step 1 (Developer Agent Implementation)

---

## 2. Stale Feedback Loop

**Detection Criteria:**
- Developer agent doesn't address all Code-Reviewer points after 2 attempts
- Same issues appear in consecutive iterations without progress
- Developer makes changes but Code-Reviewer rejects for original reasons

**When to Detect:** During Step 3 (Fix & Iterate), after iteration 2 or 3

**Example:**
```
Iteration 1: Code-Reviewer flags missing error handling
Iteration 2: Developer adds partial error handling → Code-Reviewer still flags missing coverage
Iteration 3: Developer adds more handling → Code-Reviewer STILL flags original issue
```

**Action - Escalate to User:**
```
⚠️ The Developer agent isn't fully addressing Code-Reviewer feedback after 2 attempts.

**Repeating Issue:**
- Missing comprehensive error handling for database failures

**What's happening:**
- Iteration 2: Added try-catch but only for one function
- Iteration 3: Added to two functions, but Code-Reviewer needs full service coverage

This suggests either:
1. Developer needs more specific guidance
2. Acceptance criteria should be adjusted
3. Manual intervention would be faster

What would you like to do?
```

**User Options:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "Developer isn't fully addressing feedback. How should we proceed?",
    "header": "Intervention",
    "multiSelect": false,
    "options": [
      {
        "label": "Provide specific guidance",
        "description": "I'll give Developer exact locations to fix"
      },
      {
        "label": "Adjust acceptance criteria",
        "description": "Lower quality bar for this iteration"
      },
      {
        "label": "Take over manually",
        "description": "I'll finish the implementation myself"
      }
    ]
  }]</parameter>
</invoke>
```

**Document in STATUS.md:**
```markdown
## Edge Case: Stale Feedback Loop
Detected: Iteration 3
Issue: Developer not fully addressing error handling feedback
Resolution: [User choice - manual intervention/adjusted criteria/specific guidance]
```

---

## 3. Code-Reviewer Too Strict

**Detection Criteria:**
- Reached iteration 3 without approval
- Code-Reviewer agent keeps finding new minor issues
- Feedback is technically correct but overly pedantic
- Core functionality works but reviewer wants perfection

**When to Detect:** After Step 2 (Code-Reviewer) in iteration 3

**Action - After Iteration 3:**
```
⚠️ Code-Reviewer hasn't approved after 3 iterations.

**Iteration History:**
- Iteration 1: Found 3 functional issues (FIXED)
- Iteration 2: Found 2 code quality issues (FIXED)
- Iteration 3: Found 1 performance optimization opportunity (not a blocker)

**Current State:**
- All core functionality working ✅
- All tests passing ✅
- Code-Reviewer wants: "Add caching layer for better performance"

The implementation is functional. Code-Reviewer is suggesting enhancements, not blocking issues.

What would you like to do?
```

**User Options:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "Code-Reviewer hasn't approved after 3 iterations but code is functional. Next steps?",
    "header": "Standards",
    "multiSelect": false,
    "options": [
      {
        "label": "Relax quality standards",
        "description": "Accept functional code, skip optimizations"
      },
      {
        "label": "Manual review",
        "description": "I'll review code myself and decide"
      },
      {
        "label": "One more iteration",
        "description": "Continue with iteration 4 (exception to 3-max rule)"
      }
    ]
  }]</parameter>
</invoke>
```

---

## 4. Trivial Changes Only

**Detection Criteria:**
- Code-Reviewer agent only has formatting/style feedback
- No functional or quality issues
- Examples: "Add semicolon", "Rename variable for clarity", "Add JSDoc comment"

**When to Detect:** After Step 2 (Code-Reviewer) in any iteration

**Action - Ask User Before Iterating:**
```
Code-Reviewer has only minor style suggestions:

1. Add semicolons on lines 23, 45, 67
2. Rename `data` variable to `userData` for clarity
3. Add JSDoc comment to `processPreferences` function

These are nitpicks, not functional issues. The code works correctly and tests pass.

What would you like to do?
```

**User Options:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "Code-Reviewer has only minor style suggestions. Proceed with fixes or accept as-is?",
    "header": "Style",
    "multiSelect": false,
    "options": [
      {
        "label": "Fix style issues",
        "description": "Run one more iteration for consistency"
      },
      {
        "label": "Accept current",
        "description": "Style is good enough, move forward"
      },
      {
        "label": "Manual cleanup",
        "description": "I'll fix style issues myself"
      }
    ]
  }]</parameter>
</invoke>
```

---

## 5. Breaking Changes Detected

**Detection Criteria:**
- Code-Reviewer agent flags fundamental architecture issues
- Examples: "Wrong design pattern", "Violates SOLID principles", "Doesn't scale"
- These aren't fixable with iteration - they require redesign

**When to Detect:** After Step 2 (Code-Reviewer) in any iteration

**Action - STOP IMMEDIATELY (Skip Step 3, Go to Step 4):**
```
🛑 CRITICAL: Code-Reviewer identified major architectural concerns

**Code-Reviewer Feedback:**
"This implementation uses synchronous database calls in the request handler, which will block the event loop under load. The entire approach needs to be redesigned with async/await pattern throughout."

**Assessment:**
This is not a fixable issue within the current iteration loop. It requires:
- Architectural redesign
- Potentially different libraries/patterns
- Complete reimplementation

**Recommendation:** Stop current workflow and discuss architecture before continuing.
```

**User Options:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "Code-Reviewer identified architectural issues requiring redesign. How should we proceed?",
    "header": "Architecture",
    "multiSelect": false,
    "options": [
      {
        "label": "Restart with new approach",
        "description": "Abandon current implementation, redesign with async pattern"
      },
      {
        "label": "Discuss architecture first",
        "description": "Let's align on design before implementing"
      },
      {
        "label": "Proceed anyway",
        "description": "I understand the trade-off, continue as-is"
      }
    ]
  }]</parameter>
</invoke>
```

**Document in STATUS.md:**
```markdown
## Edge Case: Architecture Issue Detected
Detected: Iteration [N]
Code-Reviewer finding: Synchronous database calls blocking event loop
Resolution: [User choice - restart/discuss/proceed anyway]
Status: Workflow STOPPED pending architectural decision
```

---

## 6. Repeating Issues Across Iterations

**Detection Criteria:**
- Exact same issue appears in Code-Reviewer feedback for 2+ consecutive iterations
- Developer agent claims to fix it but Code-Reviewer agent still flags it
- Indicates miscommunication between Developer understanding and Code-Reviewer expectations

**When to Detect:** During Step 2 (Code-Reviewer), after iteration 2 or later

**Example:**
```
Iteration 1: "Missing input validation for email format"
Iteration 2: Developer adds validation → Code-Reviewer: "Still missing email validation"
Iteration 3: Same issue persists
```

**Action - Stop and Clarify:**
```
⚠️ Same issue appearing repeatedly across iterations

**Issue:** Missing input validation for email format

**History:**
- Iteration 1: Code-Reviewer flags missing email validation
- Iteration 2: Developer adds regex check → Code-Reviewer STILL flags missing validation
- This suggests misalignment on what "validation" means

**What's needed:**
Either:
1. More specific guidance: "Use library X's email validator"
2. Example: "Should validate against RFC 5322 standard"
3. Acceptance criteria: "Must reject invalid@, @invalid, invalid@domain"

What would you like to do?
```

**User Options:**
```xml
<invoke name="AskUserQuestion">
  <parameter name="questions">[{
    "question": "Same issue repeating: 'email validation'. What specific validation is needed?",
    "header": "Clarify",
    "multiSelect": false,
    "options": [
      {
        "label": "Provide exact requirements",
        "description": "I'll specify validation rules clearly"
      },
      {
        "label": "Accept current validation",
        "description": "Developer's regex is good enough"
      },
      {
        "label": "Manual intervention",
        "description": "I'll implement the validation myself"
      }
    ]
  }]</parameter>
</invoke>
```

**After User Provides Specific Requirements:**
Update README.md with clarified requirements, then resume at Step 3 with explicit guidance for Developer agent.

---

## General Edge Case Principles

1. **Detect Early**: Monitor for edge cases starting from Step 0 (Prerequisites) and throughout all iterations
2. **Stop Quickly**: Don't waste iterations on unresolvable issues - escalate to user immediately
3. **Present Context**: Always show user the full situation with iteration history and examples
4. **Offer Options**: Give user 3 clear choices with trade-offs explained
5. **Document Resolution**: Update STATUS.md with how edge case was detected and resolved

## When to Stop Immediately

Stop the workflow immediately (don't wait for max iterations) if you detect:
- ❌ Breaking architectural issues (Edge Case #5)
- ❌ Requirements fundamentally unclear/contradictory (Edge Case #1)
- ❌ Same issue repeating 3+ times without progress (Edge Case #6)
- ❌ User explicitly requests intervention
- ❌ Developer agent produces invalid/broken code repeatedly (Edge Case #2)

In these cases, continuing iterations wastes resources. Go directly to Step 4 (Terminate) and escalate to user for guidance.

## STATUS.md Documentation Template

When an edge case is encountered, document it in STATUS.md:

```markdown
## Edge Case Encountered

**Type:** [Stale Loop / Too Strict / Architecture / Repeating Issues / etc.]
**Detected:** Iteration [N] / Step [N]
**Description:** [What happened]
**Code-Reviewer feedback:** [Verbatim feedback that triggered edge case]
**Resolution:** [User decision: manual intervention / adjusted criteria / specific guidance / etc.]
**Outcome:** [Workflow stopped / continued with new parameters / restarted / etc.]
```

## See Also

- [Complete Workflow Example](complete-workflow.md) - Standard success paths
- [Best Practices Checklist](best-practices-checklist.md) - Quick reference guide
- [Main SKILL.md](../SKILL.md) - Complete workflow specification with steps
