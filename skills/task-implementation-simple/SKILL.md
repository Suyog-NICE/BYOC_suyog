---
name: "Simple Task Implementation"
description: "Automated implementation with code review loop (max 3 iterations)"
when_to_use: "When user requests automated implementation with built-in code review and iterative refinement"
allowed-tools: "Task, AskUserQuestion, Read, TodoWrite"
---

# Simple Task Implementation

## Purpose

Automated Developer → Code-Reviewer → refinement loop. Max 3 cycles before user input.

**📚 Examples:** [Complete Workflow](examples/complete-workflow.md) | [Edge Cases](examples/edge-cases-dialogue.md) | [Best Practices](examples/best-practices-checklist.md)

## When to Use

User requests automated implementation with code review. Task must be clear (if not, use AskUserQuestion first).

## How It Works

Task tool runs subagents and returns their output. You orchestrate by reading outputs, passing feedback, checking for "APPROVED".

## Workflow (Max 3 Cycles)

**Note:** Examples use pseudo-code. Use proper `<invoke name="Task">` XML syntax when calling.

### Step 0: Verify Clarity
If task is vague → AskUserQuestion for requirements, acceptance criteria, constraints.

### Step 1: Implement
```
Task(subagent_type: "developer",
  prompt: "Implement [task]. Focus: simple code, tests, existing patterns. Don't mark complete.")
```

### Step 2: Review
```
Task(subagent_type: "general-purpose",
  prompt: "Review implementation. Output: 'APPROVED: ...' OR 'CHANGES NEEDED: [list]'
  Focus on real issues, not nitpicks.")
```
If "APPROVED" found → Step 4. Else → Step 3.

### Step 3: Fix & Iterate
```
Task(subagent_type: "developer",
  prompt: "Fix issues (Iteration [N]/3): [paste Code-Reviewer feedback verbatim]")
```
Then repeat Step 2. **Stop after 3 complete cycles.**

### Step 4: Terminate
Stop when: ✅ "APPROVED" found | ⏱️ 3 cycles done | 🔄 Same issues repeat 2+ times

Present summary + Code-Reviewer verdict, ask user for next steps via AskUserQuestion (see [examples](examples/complete-workflow.md)).

## Critical Rules

**Before:** Verify task clarity, create TODO, confirm user wants automated review
**During:** Track iterations in TODO, paste feedback verbatim, monitor for repeating issues
**After:** Show summary of all iterations + final verdict, ask user next steps, update STATUS.md

**DO:** ✅ Stop at 3 iterations | ✅ Check "APPROVED" string | ✅ Include feedback verbatim
**DON'T:** ❌ Continue past 3 without approval | ❌ Skip review | ❌ Start without clarity

## Edge Cases

See [Edge Cases Guide](examples/edge-cases-dialogue.md) for details:
- **Unclear task** → Ask user for requirements first
- **Stale loop** → Developer not addressing issues after 2 tries → escalate
- **Too strict** → After iteration 3 without approval → ask if relax standards
- **Breaking changes** → Architecture issues → STOP, discuss redesign
- **Repeating issues** → Same issue 2+ times → clarify with user

## Integration & Limits

**Works with:** STATUS.md tracking, git workflow (1 commit/iteration), PR creation, long-term memory

**Limits:** 3 iteration max, sequential execution, no auto-test execution, no discovery phase

---

**📖 Full Details:** [examples/complete-workflow.md](examples/complete-workflow.md) | [examples/edge-cases-dialogue.md](examples/edge-cases-dialogue.md) | [examples/best-practices-checklist.md](examples/best-practices-checklist.md)
