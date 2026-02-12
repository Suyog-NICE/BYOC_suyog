---
name: "Simple Task Implementation"
description: "Implementation with code review loop (max 3 iterations)"
when_to_use: "When user requests to implement a simple, straightforward task (feature, bug fix, refactoring) that would benefit from automated code review and iterative refinement"
allowed-tools: "Task, AskUserQuestion, Read, TodoWrite"
---

# Simple Task Implementation

## Overview

**Pattern:** Developer agent → Code-Reviewer agent → refinement loop (max 3 iterations)

**Use when:**
- User requests simple, well-defined implementation (feature, bug fix, refactoring)
- Task doesn't require complex architectural decisions
- Built-in code review would improve quality and catch issues early

**Examples:** "Add user preferences API endpoint" | "Fix validation bug" | "Refactor auth service"

**📚 Detailed guides:** [Complete Workflow](examples/complete-workflow.md) | [Edge Cases](examples/edge-cases-dialogue.md) | [Best Practices](examples/best-practices-checklist.md)

## Workflow Overview

**STEP 0: Setup Phase**
- Verify task directory exists
- Read repo guidelines (CLAUDE.md)
- Create README.md + STATUS.md
- Clarify requirements if needed

**ITERATION LOOP (Max 3 cycles):**

**STEP 1: Developer Agent → Implementation**
- Launch developer agent to implement code + tests
- Discover codebase patterns, write tests, verify functionality

**STEP 2: Code-Reviewer Agent → Review**
- Launch code-reviewer agent to review implementation
- Output will be either:
  - "APPROVED: [summary]" → Go to STEP 4 (Terminate)
  - "CHANGES NEEDED: [list]" → Go to STEP 3 (Fix & Iterate)

**STEP 3: Developer Agent → Fix Issues**
- Launch developer agent with reviewer feedback
- Apply fixes, run tests, update STATUS.md
- Return to STEP 2 for re-review (if under 3 iterations)

**STEP 4: Termination Phase**
- Stop the loop when:
  - Code-Reviewer approves (outputs "APPROVED"), OR
  - 3 complete iterations completed, OR
  - Same issues repeat 2+ times (no progress)
- Present summary: iterations count, changes made, final verdict
- Update STATUS.md with final state
- Ask user for next steps via AskUserQuestion

## Prerequisites (Must Complete Before Starting)

You are the orchestrating agent responsible for:

1. **Task Directory Setup**
   - Verify you're working in a task directory (e.g., `tasks/<task-name>/`)
   - If not in a task directory, stop and inform the user one must be created first

2. **Repository Guidelines**
   - Read `repos/<repo-name>/CLAUDE.md` for coding standards and patterns
   - Note any repository-specific requirements before implementation

3. **Task Documentation**
   - Create `README.md` with task description, JIRA details, requirements, acceptance criteria
   - Create `STATUS.md` with initial implementation plan

4. **Requirements Clarity**
   - If task is vague or lacks clear requirements, use AskUserQuestion to clarify before proceeding
   - Confirm user wants code review loop (vs. direct implementation)

## Workflow Steps

**Note:** Examples below use pseudo-code. Use proper `<invoke name="Task">` XML syntax when calling.

### Step 0: Setup and Verify

Complete all items in [Prerequisites](#prerequisites-must-complete-before-starting) section above.

### Step 1: Developer Agent - Implement

```
Task(subagent_type: "developer",
  prompt: "Implement [task]. Requirements:
  - Discover and follow existing codebase patterns if needed
  - Write simple, maintainable code with comprehensive tests
  - Run tests automatically to verify functionality
  Don't mark task complete - this is iteration [N] of code review cycle.")
```

### Step 2: Code-Reviewer Agent - Review

```
Task(subagent_type: "code-reviewer",
  prompt: "Review the implementation.

  Output format:
  - If satisfactory: 'APPROVED: [brief summary of what works well]'
  - If needs changes: 'CHANGES NEEDED: [numbered list with Issue/Why/Fix for each]'

  Focus on real issues (bugs, missing tests, security), not nitpicks.")
```

**Check the output:**
- If "APPROVED" string found → Go to Step 4 (Terminate)
- If "CHANGES NEEDED" found → Go to Step 3 (Fix & Iterate)

### Step 3: Developer Agent - Fix & Iterate

Update STATUS.md with current iteration number and reviewer feedback, then:

```
Task(subagent_type: "developer",
  prompt: "Fix issues from Code-Reviewer (Iteration [N]/3):

  [paste Code-Reviewer feedback verbatim here]

  After fixing:
  - Run tests to verify fixes work correctly
  - Update STATUS.md with changes made")
```

Return to Step 2 (Review). **Stop after 3 complete cycles** (Developer → Reviewer → Developer → Reviewer → Developer → Reviewer).

### Step 4: Terminate

**Stop the loop when:**
- ✅ Code-Reviewer outputs "APPROVED" string
- ⏱️ 3 complete iteration cycles completed
- 🔄 Same issues repeat 2+ times (no progress being made)

**Then:**
1. Update STATUS.md with final state and outcomes
2. Present summary to user:
   - Number of iterations completed
   - Key changes made in each iteration
   - Final Code-Reviewer verdict
3. Use AskUserQuestion to ask user for next steps (see [examples](examples/complete-workflow.md))

## Rules

### ✅ DO
- Verify task directory exists before starting
- Read repository guidelines (`repos/<repo-name>/CLAUDE.md`) first
- Update STATUS.md after each iteration with progress
- Paste Code-Reviewer feedback verbatim to Developer agent
- Check for "APPROVED" string in Code-Reviewer output
- Stop at 3 iterations maximum
- Document final state in STATUS.md

### ❌ DON'T
- Start without verifying task directory and prerequisites
- Skip reading repository guidelines
- Continue past 3 iterations without user approval
- Skip code review step
- Start with unclear requirements
- Modify or summarize Code-Reviewer feedback before passing to Developer

## Edge Cases

See [Edge Cases Guide](examples/edge-cases-dialogue.md) for detailed handling:

| Situation | Detection | Action |
|-----------|-----------|--------|
| **Unclear task** | Missing acceptance criteria | Use AskUserQuestion for requirements |
| **Stale loop** | Developer ignoring feedback after 2 iterations | Escalate to user |
| **Too strict reviewer** | No approval after iteration 3 | Ask user if should relax standards |
| **Architecture issues** | Design problems flagged | STOP immediately, discuss redesign with user |
| **Repeating issues** | Exact same issue 2+ times | Clarify with user what's blocking progress |

## Integration & Limits

**Works with:**
- STATUS.md progress tracking
- Git workflow (1 commit per iteration recommended)
- Pull request creation after approval
- Long-term memory storage of learnings

**Limits:**
- Maximum 3 iterations before user decision required
- Sequential execution only (no parallel review)

## Terminology

- **Task tool**: Launches subagents (Developer agent, Code-Reviewer agent)
- **Developer agent**: Uses subagent_type "developer" - implements code
- **Code-Reviewer agent**: Uses subagent_type "code-reviewer" - reviews code for quality
- **STATUS.md**: Implementation plan and progress log (updated after each iteration)
- **Task directory**: File system folder (`tasks/<task-name>/`) for isolated work with git worktrees
- **Iteration**: One complete cycle of Developer → Code-Reviewer → feedback

---

**📖 Full Details:** [Complete Workflow](examples/complete-workflow.md) | [Edge Cases](examples/edge-cases-dialogue.md) | [Best Practices](examples/best-practices-checklist.md)
