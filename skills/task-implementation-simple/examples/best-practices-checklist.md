# Best Practices Checklist

Use this checklist as a reference when implementing the task-implementation-simple workflow.

## ✅ DO: Essential Practices

### Workflow Management
- **Track iteration count explicitly in TODO list**
  - Update TODO after each complete cycle
  - Format: "Iteration 1: Developer → Review → Fix (if needed)"
  - Helps with resumability and context tracking

- **Include Code-Reviewer feedback verbatim**
  - Copy-paste the ENTIRE feedback into Developer's next prompt
  - Don't summarize or paraphrase - exact wording matters
  - Preserves context and specificity

- **Stop at exactly 3 iterations**
  - Even if not approved, stop at iteration 3
  - Ask user for next steps at termination
  - Exception: User explicitly requests continuation

### Communication
- **Ask user for next steps at termination**
  - Use AskUserQuestion with clear options
  - Present Code-Reviewer's final status
  - Show summary of all iterations

- **Focus Code-Reviewer on practical issues**
  - Prompt should emphasize "real issues, not nitpicks"
  - Examples: bugs, missing error handling, test gaps
  - Avoid: formatting, minor style preferences

- **Check for "APPROVED" string in output**
  - Exact match: "APPROVED:" in Code-Reviewer response
  - Case-sensitive detection
  - If absent, assume CHANGES NEEDED

### Quality Gates
- **Verify task clarity before starting**
  - If ANY ambiguity, use AskUserQuestion first
  - Don't guess requirements
  - Better to clarify than iterate incorrectly

## ❌ DON'T: Anti-Patterns to Avoid

### Workflow Violations
- **Don't continue beyond 3 iterations without user approval**
  - Respect the 3-iteration maximum strictly
  - Even if "close to approval"
  - Prevents infinite loops and wasted resources

- **Don't skip review step to save time**
  - Every implementation must be reviewed
  - Even if "looks perfect"
  - Review is the core value of this workflow

- **Don't assume approval if Code-Reviewer is silent**
  - Only "APPROVED:" string counts as approval
  - Empty response = treat as needs revision
  - When in doubt, ask user

### Agent Communication
- **Don't make Developer and Code-Reviewer communicate directly**
  - YOU (orchestrator) are the intermediary
  - Read Code-Reviewer output → pass to Developer
  - Never: "Developer, check with Code-Reviewer"

- **Don't let Code-Reviewer give vague feedback**
  - Prompt should demand: specific, actionable, numbered list
  - If vague, re-prompt: "Provide specific line numbers and fixes"
  - Good: "Line 45: Add try-catch around database call"
  - Bad: "Error handling needs improvement"

### Scope Creep
- **Don't start workflow without clear task description**
  - Missing: acceptance criteria → STOP, clarify first
  - Missing: technical constraints → STOP, clarify first
  - Unclear "done" definition → STOP, clarify first

- **Don't add features beyond task scope**
  - Developer should implement exactly what's asked
  - No "while we're here" additions
  - Extra features = scope creep = wasted iterations

## 🚦 Quality Gates at Each Phase

### After Developer Implementation
**Minimum Standards:**
- ✅ Code compiles/runs without errors
- ✅ Tests exist for main functionality
- ✅ Tests pass
- ✅ Follows obvious codebase patterns

**Red Flags (stop and escalate):**
- ❌ Code doesn't compile
- ❌ No tests created
- ❌ Completely different pattern than existing code
- ❌ Developer says "I don't know how to test this"

### After Code-Reviewer Feedback
**Good Feedback Characteristics:**
- ✅ Specific, numbered list of issues
- ✅ Each issue has: what, why, how-to-fix
- ✅ Clear verdict: "APPROVED" or "CHANGES NEEDED"
- ✅ Practical focus (bugs, tests, quality)

**Bad Feedback Characteristics:**
- ❌ Vague: "Code quality could be better"
- ❌ No clear verdict (neither APPROVED nor CHANGES NEEDED)
- ❌ Only stylistic nitpicks
- ❌ Contradicts previous iteration's approval

**Action on Bad Feedback:**
Re-prompt Code-Reviewer with: "Provide specific, numbered feedback. Format: Issue/Why/Fix for each point."

### After Iteration 2
**Check for Warning Signs:**
- ⚠️ Same issues appearing again? → Stop, ask user for guidance
- ⚠️ Developer not addressing feedback? → Stop, escalate
- ⚠️ New unrelated issues appearing? → Evaluate if scope creep
- ⚠️ Code-Reviewer getting stricter? → Note for iteration 3 decision

### After Iteration 3 (Maximum)
**Mandatory Actions:**
1. Present complete summary of all 3 iterations
2. Show Code-Reviewer's final status (APPROVED or not)
3. Ask user for explicit next steps via AskUserQuestion
4. Document outcome in STATUS.md

**Never:**
- Continue to iteration 4 without user approval
- Assume approval if Code-Reviewer status is unclear
- Skip user input phase

## 📊 Iteration Success Metrics

### Iteration 1: Setting Baseline
**Typical Outcome:** 2-5 issues found
**Good Signs:** Clear, fixable issues (error handling, tests, naming)
**Red Flags:** Fundamental design problems, unclear requirements

### Iteration 2: Refinement
**Typical Outcome:** 1-2 remaining issues OR approval
**Good Signs:** Developer addressed all iteration 1 feedback
**Red Flags:** Same issues reappearing, new major issues

### Iteration 3: Finalization
**Typical Outcome:** Approval OR minor remaining items
**Good Signs:** Only style/optimization suggestions remain
**Red Flags:** Still has functional bugs, core issues unresolved

## 🎯 When to Escalate to User

### Immediate Escalation (Don't Wait)
- 🔴 Breaking architectural issues detected
- 🔴 Task requirements are fundamentally unclear
- 🔴 Same issue repeated 3+ times
- 🔴 Developer produces broken code repeatedly

### After Iteration 2 Escalation
- 🟡 Same issues appearing twice
- 🟡 Developer not fully addressing feedback
- 🟡 Code-Reviewer getting stricter each iteration

### After Iteration 3 Escalation
- 🟢 No approval yet but code is functional
- 🟢 Only minor/style issues remaining
- 🟢 Code-Reviewer wants optimizations (not blockers)

## 💡 Pro Tips

### Efficiency
1. **Batch feedback**: Code-Reviewer should find ALL issues at once, not drip-feed
2. **Specific prompts**: Include file paths and line numbers in Developer fix prompts
3. **Context preservation**: Keep full Code-Reviewer feedback in conversation history
4. **TODO discipline**: Update TODO immediately after each step, not at end

### Quality
1. **Practical focus**: Functional > Stylistic > Optimization
2. **Test coverage**: Every Developer implementation should include tests
3. **Pattern adherence**: Always reference existing codebase patterns
4. **Error handling**: Code-Reviewer should always check for this

### User Experience
1. **Clear communication**: Tell user what's happening at each phase
2. **Meaningful summaries**: Don't just say "done", show what was fixed
3. **Honest status**: If not approved after 3 iterations, say so clearly
4. **Option presentation**: Give user real choices with trade-offs explained

## 📝 Checklist for Orchestrating Agent

Before starting workflow:
- [ ] Task description is clear and actionable
- [ ] User confirmed they want automated review
- [ ] Created TODO with iteration tracking structure

During each iteration:
- [ ] Launched Developer with clear, specific prompt
- [ ] Launched Code-Reviewer with feedback format requirements
- [ ] Checked for "APPROVED" string in Code-Reviewer output
- [ ] Updated TODO with iteration outcome
- [ ] Monitored for repeating issues

At termination:
- [ ] Prepared summary of all iterations
- [ ] Included Code-Reviewer's final verdict
- [ ] Created AskUserQuestion with next step options
- [ ] Updated STATUS.md with implementation outcome

---

**Remember:** The goal is iterative improvement with automated feedback, not perfection. After 3 iterations, give the user a decision point regardless of approval status.
