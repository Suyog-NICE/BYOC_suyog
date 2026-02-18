# Quick Reference & Troubleshooting

This document provides checklists for each phase and troubleshooting guidance for common issues.

**Quick Links:**
- [Phase Checklists](#phase-checklists)
- [Common Failures & Fixes](#common-failures--fixes)
- [Limits](#limits)

---

## Phase Checklists

### Phase 0: Team Setup
- [ ] TeamCreate("task-impl-<task-name>")
- [ ] TaskCreate for architecture phase (2 tasks)
- [ ] Store ORIGINAL_PROMPT.md
- [ ] Initialize README.md
- [ ] Update STATUS.md with team info

### Phase 1: Architecture
- [ ] Spawn architect (with team_name, unique name)
- [ ] Wait for SendMessage (plan complete)
- [ ] Spawn adversarial-reviewer
- [ ] Wait for SendMessage (verdict)
- [ ] Refine if needed (max 2 cycles)
- [ ] User confirms plan with AskUserQuestion

### Phase 2: Implementation
- [ ] Read IMPLEMENTATION_PLAN.md
- [ ] TaskCreate for each stream (set dependencies)
- [ ] Spawn developers (parallel: SINGLE message, sequential: one at a time)
- [ ] Monitor via TaskList and SendMessage
- [ ] Wait for completion messages from all devs

### Phase 3: Code Review
- [ ] TaskCreate review task for each stream
- [ ] Spawn reviewers
- [ ] Monitor dev ↔ reviewer communication
- [ ] Wait for approval messages from all reviewers
- [ ] Max 3 iterations per stream

### Phase 4: Integration
- [ ] TaskCreate for branch verification and integration review
- [ ] Perform Step 9a: Branch dependency verification
- [ ] Perform Step 9b: Component integration review
- [ ] Mark tasks completed
- [ ] Max 2 integration fix cycles

### Phase 5: Cleanup
- [ ] Create CHANGES.md
- [ ] Update STATUS.md
- [ ] Update README.md
- [ ] Read team config
- [ ] SendMessage shutdown to all members
- [ ] Wait for approvals (max 2 min each)
- [ ] TeamDelete
- [ ] Present summary with AskUserQuestion

---

## Common Failures & Fixes

### Team Coordination Issues

**Agents don't claim tasks**
- **Problem**: Not following task coordination protocol
- **Fix**: Ensure spawn prompts include explicit TaskList/TaskUpdate instructions
- **Verify**: Check that prompts have "📋 TEAM COORDINATION (CRITICAL)" section

**No communication from agents**
- **Problem**: Agents not using SendMessage
- **Fix**: Spawn prompts must include SendMessage examples and protocols
- **Verify**: Check that prompts have "💬 COMMUNICATION" and "✅ WHEN DONE" sections with SendMessage examples

**Team lead polling agents**
- **Problem**: Using wrong pattern (checking TaskList repeatedly or guessing)
- **Fix**: Wait for SendMessage, don't poll
- **Pattern**: After spawning agent, wait passively for message arrival

**Agents don't shutdown**
- **Problem**: Not responding to shutdown_request
- **Fix**: Spawn prompts must include shutdown_response protocol
- **Verify**: Check that prompts have "🔄 SHUTDOWN PROTOCOL" section

**Team resources not cleaned**
- **Problem**: Forgot TeamDelete
- **Fix**: Always call TeamDelete after all agents shutdown
- **Checklist**: Phase 5 cleanup must include TeamDelete

### Parallel Work Issues

**Parallel executed sequentially**
- **Problem**: Launched in separate messages
- **Fix**: Use SINGLE message with MULTIPLE Task calls
- **Example**: Don't do: `Task(dev-a)`, then in next message `Task(dev-b)`. Do: One message with both Task calls

**Agents working on same files**
- **Problem**: Incorrectly marked as parallel (⚡) in plan
- **Fix**: Mark as sequential (🔗) if any file overlap or dependencies
- **Prevention**: Adversarial reviewer should catch this during plan review

### Implementation Issues

**Cross-repo mismatch**
- **Problem**: No integration review
- **Fix**: Always run Phase 4 for multi-repo or parallel work
- **Checklist**: Phase 4 is mandatory for any parallel work

**Working in wrong directory**
- **Problem**: Code changes in `dx-claude/repos/`
- **Fix**: All spawn prompts specify task directory worktrees
- **Pattern**: Always use `dx-claude/tasks/<task-name>/[repo]/`

**Stuck in review**
- **Problem**: Same issues 2+ times or 3 iterations reached
- **Fix**: Escalate to user after 3 iterations or repeated issues
- **Process**: Reviewer sends escalation message to team-lead, team-lead uses AskUserQuestion

### Documentation Issues

**Missing documentation**
- **Problem**: No CHANGES.md or ORIGINAL_PROMPT.md
- **Fix**: Phase 0 and Phase 5 are mandatory
- **Checklist**: Both phases have required documentation steps

**Incomplete change log**
- **Problem**: CHANGES.md missing files/commits
- **Fix**: Collect from developer completion messages
- **Pattern**: Developers must list all files/commits in completion SendMessage

**Wrong branch base**
- **Problem**: Feature branch created from wrong source or PR targets wrong base
- **Fix**: Verify in Step 9a before completing
- **Commands**:
  ```bash
  git -C <repo> merge-base --fork-point origin/master <branch>
  gh pr list --repo <owner>/<repo> --head <branch> --json baseRefName
  ```

**Missing dependency chain**
- **Problem**: CHANGES.md lacks branch dependency diagram
- **Fix**: Always document branch relationships in Phase 5
- **Template**:
  ```
  master
  ├─ feature/stream-a (independent) → PR to master
  └─ feature/stream-b (independent) → PR to master
  ```

### Architectural Issues

**Over-engineered**
- **Problem**: Plan grows in refinement cycles
- **Fix**: After 2 cycles, present both versions to user
- **Escalation**: Use AskUserQuestion to let user choose simpler or more complex approach

**Under-specified streams**
- **Problem**: Streams don't have clear boundaries or requirements
- **Fix**: Adversarial reviewer should catch this
- **Pattern**: Each stream needs: repository, component, requirements, acceptance criteria

---

## Limits

### Iteration Limits
- **2 architectural refinement cycles max**
  - If not resolved after 2 cycles, present options to user
- **3 code review iterations max per stream** (separate counts)
  - Track iterations per stream independently
  - If not resolved after 3 iterations, escalate to user
- **2 integration fix cycles max**
  - After 2 cycles, escalate unresolved issues to user

### Timeout Limits
- **2 minutes max wait per agent shutdown**
  - Send shutdown_request
  - Wait up to 2 minutes for shutdown_response
  - If no response, proceed with TeamDelete

### Structural Limits
- **Parallel only for truly independent work** (⚡ in plan)
  - No shared files
  - Clear interfaces
  - Independent tests
  - No dependencies
- **If any dependency exists, use sequential** (🔗)

---

## Troubleshooting Workflow

### When Something Goes Wrong

1. **Identify the phase**
   - What phase are you in?
   - Check STATUS.md for current state

2. **Check the pattern**
   - Team coordination: Are agents claiming tasks?
   - Communication: Are SendMessage calls being made?
   - Spawning: Are all agents using team_name?

3. **Review the checklist**
   - Use phase checklist above
   - What step was skipped or incorrect?

4. **Apply the fix**
   - Use "Common Failures & Fixes" section
   - Apply the specific fix for your issue

5. **Prevent recurrence**
   - Update spawn prompts if needed
   - Add reminders to phase instructions
   - Document in CHANGES.md for learning

### Escalation to User

Use AskUserQuestion when:
- Max iterations reached (architecture: 2, review: 3, integration: 2)
- Same issues appear 2+ times in review
- Architectural decision needed (simple vs complex)
- Agent rejects shutdown (investigate why)
- Blocked on external dependency

### Debug Commands

```bash
# Check team configuration
cat ~/.claude/teams/task-impl-<task-name>/config.json

# Check task list
ls ~/.claude/tasks/task-impl-<task-name>/

# Check which agents are in team
jq '.members' ~/.claude/teams/task-impl-<task-name>/config.json

# Verify branch source
git -C repos/<repo> merge-base --fork-point origin/master <branch>

# Check PR base
gh pr list --repo <owner>/<repo> --head <branch> --json baseRefName,headRefName
```

---

## Best Practices

### Before Starting
1. Confirm task is complex enough (3+ components OR architecture OR multi-repo)
2. If simple, use task-implementation-simple instead
3. Gather all context and requirements before Phase 0

### During Execution
1. Follow checklists religiously
2. Wait for SendMessage - don't poll or guess
3. Track iterations per stream separately
4. Document everything in real-time

### After Completion
1. Verify all documentation created
2. Ensure all agents shutdown gracefully
3. Confirm TeamDelete completed
4. Archive or cleanup task directory

---

**Complexity threshold reminder:** Use this skill for 3+ components/architectural decisions/multi-repo work, otherwise use task-implementation-simple.

---

**End of Reference Guide**

For overview and workflow, see [SKILL.md](SKILL.md).
For phase-by-phase instructions, see [PHASES.md](PHASES.md).
For agent spawn templates, see [AGENT_TEMPLATES.md](AGENT_TEMPLATES.md).
