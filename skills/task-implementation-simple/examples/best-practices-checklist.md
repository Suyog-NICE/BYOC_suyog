# Best Practices Checklist

Quick reference for orchestrating the task-implementation-simple workflow. All practices align with the [main workflow specification](../SKILL.md).

## ✅ DO: Essential Practices

### Setup Phase (Step 0)
- **Verify task directory exists first**
  - Check you're working in `tasks/<task-name>/` directory
  - If not in task directory → Stop, inform user one must be created
  - Never proceed without proper task directory setup

- **Read repository guidelines before starting**
  - Always read `repos/<repo-name>/CLAUDE.md` first
  - Note repository-specific coding standards and patterns
  - Apply these standards throughout implementation

- **Document task requirements clearly**
  - Create README.md with task description, JIRA details, requirements
  - Create STATUS.md with initial implementation plan
  - Document acceptance criteria explicitly

- **Clarify requirements if unclear**
  - Use AskUserQuestion if any ambiguity exists
  - Don't guess requirements or acceptance criteria
  - Better to clarify upfront than iterate incorrectly

### Workflow Management
- **Track iteration count in STATUS.md**
  - Update STATUS.md after each complete cycle
  - Format: "## Iteration [N]: [Phase]" with status and outcomes
  - Helps with resumability and progress tracking

- **Pass Code-Reviewer feedback verbatim**
  - Copy-paste the ENTIRE feedback into Developer agent's prompt
  - Don't summarize, paraphrase, or modify
  - Exact wording preserves context and specificity

- **Stop at exactly 3 iterations**
  - Even if not approved, stop at iteration 3
  - Present summary and ask user for next steps
  - Exception: User explicitly requests continuation

### Agent Communication
- **Use correct subagent types**
  - Developer agent: `subagent_type="developer"`
  - Code-Reviewer agent: `subagent_type="code-reviewer"`

- **Check for "APPROVED" string in output**
  - Exact match: "APPROVED:" in Code-Reviewer response
  - Case-sensitive detection
  - If absent, assume CHANGES NEEDED

- **Present clear next steps at termination**
  - Use AskUserQuestion with 3 specific options
  - Include Code-Reviewer's final verdict
  - Show summary of all iterations completed

### Quality Focus
- **Focus Code-Reviewer on practical issues**
  - Prompt should emphasize "real issues, not nitpicks"
  - Examples: bugs, missing error handling, test gaps, security
  - Avoid: minor formatting, trivial style preferences

- **Update STATUS.md throughout workflow**
  - After Developer implementation → document what was built
  - After Code-Reviewer feedback → document issues found
  - After fixes → document what was changed
  - At termination → document final state and verdict

## ❌ DON'T: Anti-Patterns to Avoid

### Setup Violations
- **Don't skip task directory verification**
  - Always check you're in a proper task directory first
  - Never work in the repos/ directory directly
  - Stop if prerequisites aren't met

- **Don't skip reading repository guidelines**
  - Each repository has specific patterns and standards
  - Ignoring these leads to code that doesn't fit the codebase
  - Always read `repos/<repo-name>/CLAUDE.md` first

- **Don't start with unclear requirements**
  - Missing acceptance criteria → STOP, clarify first
  - Missing technical constraints → STOP, clarify first
  - Unclear "done" definition → STOP, clarify first

### Workflow Violations
- **Don't continue beyond 3 iterations without approval**
  - Respect the 3-iteration maximum strictly
  - Even if "close to approval"
  - Prevents infinite loops and wasted resources

- **Don't skip code review step**
  - Every implementation must be reviewed
  - Even if "looks perfect"
  - Review is the core value of this workflow

- **Don't assume approval if Code-Reviewer is silent**
  - Only "APPROVED:" string counts as approval
  - Empty response = treat as needs revision
  - When in doubt, ask user

### Agent Communication
- **Don't make agents communicate directly**
  - YOU (orchestrator) are the intermediary
  - Read Code-Reviewer output → pass to Developer agent
  - Never prompt: "Developer, check with Code-Reviewer"

- **Don't accept vague Code-Reviewer feedback**
  - Require: specific, actionable, numbered list
  - Format: Issue/Why/Fix for each point
  - Good: "Line 45: Add try-catch around database call"
  - Bad: "Error handling needs improvement"

- **Don't modify feedback before passing**
  - Paste Code-Reviewer feedback verbatim
  - Don't summarize: "They want error handling"
  - Don't editorialize: "I think they mean..."

### Scope Management
- **Don't let Developer add extra features**
  - Implement exactly what's asked
  - No "while we're here" additions
  - Extra features = scope creep = wasted iterations

- **Don't ignore STATUS.md updates**
  - Document progress after every step
  - Don't skip updates "to save time"
  - STATUS.md is critical for resumability

## 🚦 Quality Gates at Each Step

### Step 0: Setup Phase
**Must Have:**
- ✅ Task directory exists and verified
- ✅ Repository guidelines read
- ✅ README.md with requirements created
- ✅ STATUS.md with initial plan created
- ✅ Requirements are clear and unambiguous

**Red Flags (stop and clarify):**
- ❌ Not in a task directory
- ❌ Requirements are vague or contradictory
- ❌ No acceptance criteria defined
- ❌ Technical constraints unclear

### Step 1: After Developer Implementation
**Minimum Standards:**
- ✅ Code compiles/runs without errors
- ✅ Tests exist for main functionality
- ✅ Tests pass
- ✅ Follows existing codebase patterns

**Red Flags (stop and escalate):**
- ❌ Code doesn't compile
- ❌ No tests created
- ❌ Completely different pattern than existing code
- ❌ Developer says "I don't know how to test this"

### Step 2: After Code-Reviewer Feedback
**Good Feedback Characteristics:**
- ✅ Specific, numbered list of issues
- ✅ Each issue has: what, why, how-to-fix
- ✅ Clear verdict: "APPROVED" or "CHANGES NEEDED"
- ✅ Practical focus (bugs, tests, security, quality)

**Bad Feedback Characteristics:**
- ❌ Vague: "Code quality could be better"
- ❌ No clear verdict (neither APPROVED nor CHANGES NEEDED)
- ❌ Only stylistic nitpicks
- ❌ Contradicts previous iteration's feedback

**Action on Bad Feedback:**
Re-prompt Code-Reviewer: "Provide specific, numbered feedback. Format: Issue/Why/Fix for each point."

### Step 3: After Developer Fixes (Iteration 2+)
**Check for Warning Signs:**
- ⚠️ Same issues appearing again? → Stop, ask user for guidance (see [Edge Cases](edge-cases-dialogue.md#6-repeating-issues-across-iterations))
- ⚠️ Developer not addressing feedback? → Stop, escalate (see [Edge Cases](edge-cases-dialogue.md#2-stale-feedback-loop))
- ⚠️ New unrelated issues appearing? → Evaluate if scope creep
- ⚠️ Code-Reviewer getting stricter? → Note for iteration 3 decision

### Step 4: Termination (After Iteration 3 Maximum)
**Mandatory Actions:**
1. Update STATUS.md with final state
2. Present complete summary of all iterations to user
3. Show Code-Reviewer's final status (APPROVED or not)
4. Ask user for explicit next steps via AskUserQuestion

**Never:**
- Continue to iteration 4 without user approval
- Assume approval if Code-Reviewer status is unclear
- Skip user input phase

## 📊 Iteration Success Patterns

### Iteration 1: Setting Baseline
**Typical Outcome:** 2-5 issues found
**Good Signs:** Clear, fixable issues (error handling, tests, naming)
**Red Flags:** Fundamental design problems, unclear requirements
**Action:** If red flags → Stop immediately, escalate to user

### Iteration 2: Refinement
**Typical Outcome:** 1-2 remaining issues OR approval
**Good Signs:** Developer addressed all iteration 1 feedback
**Red Flags:** Same issues reappearing, new major issues surfacing
**Action:** If red flags → Escalate early (don't wait for iteration 3)

### Iteration 3: Finalization
**Typical Outcome:** Approval OR minor remaining items
**Good Signs:** Only style/optimization suggestions remain
**Red Flags:** Still has functional bugs, core issues unresolved
**Action:** Always escalate to user after this iteration regardless of outcome

## 🎯 When to Escalate to User

### Immediate Escalation (Don't Wait)
- 🔴 Breaking architectural issues detected (see [Edge Cases](edge-cases-dialogue.md#5-breaking-changes-detected))
- 🔴 Task requirements fundamentally unclear (see [Edge Cases](edge-cases-dialogue.md#1-unclear-task-description))
- 🔴 Same issue repeated 3+ times (see [Edge Cases](edge-cases-dialogue.md#6-repeating-issues-across-iterations))
- 🔴 Developer produces broken code repeatedly (see [Edge Cases](edge-cases-dialogue.md#2-stale-feedback-loop))

### After Iteration 2 Escalation
- 🟡 Same issues appearing twice without full resolution
- 🟡 Developer not fully addressing feedback
- 🟡 Code-Reviewer getting stricter each iteration

### After Iteration 3 Escalation
- 🟢 No approval yet but code is functional (see [Edge Cases](edge-cases-dialogue.md#3-code-reviewer-too-strict))
- 🟢 Only minor/style issues remaining (see [Edge Cases](edge-cases-dialogue.md#4-trivial-changes-only))
- 🟢 Code-Reviewer wants optimizations (not blockers)

## 💡 Pro Tips

### Efficiency
1. **Batch feedback**: Code-Reviewer should find ALL issues at once, not drip-feed over iterations
2. **Specific prompts**: Include file paths and line numbers when prompting Developer agent to fix issues
3. **Context preservation**: Keep full Code-Reviewer feedback in conversation history
4. **STATUS.md discipline**: Update immediately after each step, not at end of workflow

### Quality
1. **Practical focus**: Functional issues > Code quality > Stylistic > Optimization
2. **Test coverage**: Every Developer implementation should include comprehensive tests
3. **Pattern adherence**: Always reference and follow existing codebase patterns
4. **Error handling**: Code-Reviewer should always check for comprehensive error handling

### User Experience
1. **Clear communication**: Tell user what's happening at each phase and iteration
2. **Meaningful summaries**: Don't just say "done", show what was implemented and fixed
3. **Honest status**: If not approved after 3 iterations, communicate clearly with reasoning
4. **Option presentation**: Give user real choices with trade-offs explained via AskUserQuestion

### Repository Integration
1. **Read CLAUDE.md first**: Repository-specific guidelines override general patterns
2. **Respect conventions**: Naming, architecture, testing patterns from existing code
3. **Check dependencies**: Understand what libraries and patterns are already in use
4. **Follow precedent**: Look for similar implementations as examples

## 📝 Orchestrating Agent Checklist

### Before Starting Workflow (Step 0)
- [ ] Verified working in task directory (e.g., `tasks/<task-name>/`)
- [ ] Read repository guidelines (`repos/<repo-name>/CLAUDE.md`)
- [ ] Created README.md with task description and requirements
- [ ] Created STATUS.md with initial implementation plan
- [ ] Requirements are clear (or clarified via AskUserQuestion)
- [ ] User confirmed they want automated review loop

### During Each Iteration
- [ ] Launched Developer agent (subagent_type="developer") with clear, specific prompt
- [ ] Launched Code-Reviewer agent (subagent_type="code-reviewer") with feedback format requirements
- [ ] Checked for "APPROVED" string in Code-Reviewer output
- [ ] Updated STATUS.md with iteration outcome and key changes
- [ ] Monitored for repeating issues or stale feedback loops
- [ ] Pasted Code-Reviewer feedback verbatim into Developer fix prompt

### At Termination (Step 4)
- [ ] Updated STATUS.md with final state and outcomes
- [ ] Prepared comprehensive summary of all iterations
- [ ] Included Code-Reviewer's final verdict (APPROVED or not)
- [ ] Created AskUserQuestion with 3 clear next step options
- [ ] Presented trade-offs for each option clearly

## 🔄 Workflow State Management

### STATUS.md Structure
Use this structure for clear progress tracking:

```markdown
# Implementation Plan: [Task Name]

## Current Status: [In Progress - Iteration N / APPROVED / Needs Decision]

## Plan
1. [ ] Implementation step 1
2. [ ] Implementation step 2
...

## Iterations
### Iteration 1: Initial Implementation
Status: [In progress / Complete]
Developer output: [Summary of what was built]
Files changed: [List of files]

### Iteration 1: Code Review
Status: [Complete]
Code-Reviewer feedback: [Summary of issues found]
Decision: [Proceed to iteration 2 / APPROVED]

### Iteration 2: Fix Issues
...

## Summary
Total iterations: [N] (max 3)
Final status: [APPROVED / NOT APPROVED / etc.]
...
```

### Conversation State Tracking
As orchestrating agent, maintain awareness of:
- Current iteration number (1, 2, or 3)
- Current step (0=Setup, 1=Implement, 2=Review, 3=Fix, 4=Terminate)
- Approval status (APPROVED found = true/false)
- Repeating issues (track what's been flagged multiple times)

---

**Remember:** The goal is iterative improvement with automated feedback, not perfection. After 3 iterations, present a decision point to the user regardless of approval status.

## See Also

- [Complete Workflow Example](complete-workflow.md) - Full walkthrough with detailed examples
- [Edge Cases Guide](edge-cases-dialogue.md) - Handling unusual situations
- [Main SKILL.md](../SKILL.md) - Complete workflow specification
