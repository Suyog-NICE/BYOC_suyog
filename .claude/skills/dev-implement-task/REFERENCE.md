# Reference: Rules, Edge Cases, Checklists & Failures

Applies to both Simple Path and Complex Path unless noted otherwise.

---

# Rules

## ✅ DO

**Both Paths:**
- Verify task directory exists before starting
- Create team with TeamCreate before spawning teammates
- Read repository guidelines (`repos/<repo-name>/CLAUDE.md`) first
- Update STATUS.md after major milestones
- **Spawn teammates from dx-claude root directory** (never from subdirectories)
- Let teammates communicate peer-to-peer (don't relay messages)
- Be patient with idle notifications (idle = waiting, not done)
- Gracefully shut down teammates before deleting team
- Document final state in STATUS.md
- Present summary and ask user for next steps

**Working Directory:**
- **Default to task directory worktrees** (`dx-claude/tasks/<task-name>/`)
- **Use `dx-claude/repos/` only if user explicitly requests it**
- When user doesn't specify, always use task directory

**Pull Request Structuring:**
- Keep each PR small and logically structured (one feature/fix/refactoring)
- Split large tasks into multiple PRs with clear dependency chains
- Create separate worktrees for multiple PRs in same repository
- Set correct base branch: `master` for independent PRs, parent PR's branch for dependent PRs
- Verify base branch before creating PR
- Document all PRs and their dependencies in CHANGES.md

**Complex Path Additional:**
- Store ORIGINAL_PROMPT.md in Phase 0
- Launch parallel work in SINGLE message with MULTIPLE Task calls
- Verify branch dependencies (Step 7) before integration review
- Create comprehensive CHANGES.md with all modifications
- Track iterations separately for each stream
- Document branch dependency chain in CHANGES.md
- Consider splitting work into multiple PRs if changes are logically separable

## ❌ DON'T

**Both Paths:**
- Start without verifying task directory and prerequisites
- Skip creating team (teammates need team context)
- Spawn teammates from subdirectories (they won't inherit .claude/ config)
- Manually relay messages between teammates (they communicate directly)
- Comment on teammate idle state (it's normal)
- Continue past iteration limits without user approval
- Skip code review step
- Start with unclear requirements
- Delete team before shutting down teammates (will fail)

**Working Directory:**
- **Don't assume repos/ without asking**: Default to task directory worktrees unless user explicitly requests repos/
- **Don't mix approaches**: Pick one location per task (either all worktrees or all repos/)

**Pull Request Structuring:**
- Create monolithic PRs for large tasks (split into multiple smaller PRs)
- Forget to set correct base branch (independent PRs → master, dependent PRs → parent PR's branch)
- Create PRs without documenting dependency chain in CHANGES.md
- Reuse same worktree for multiple PRs (use separate worktrees)

**Complex Path Additional:**
- Launch parallel streams in separate messages
- Skip architectural phase for complex tasks
- Skip integration review for parallel or multi-repo work
- Forget to verify branch dependencies before declaring integration complete

---

# Edge Cases

## Path Selection Uncertainty

**Detection:** Unsure if Simple or Complex path is appropriate
**Action:** Start with Simple Path. If architectural issues emerge during first iteration, stop and escalate to user with recommendation to switch to Complex Path.

## Unclear Requirements

**Detection:** Missing acceptance criteria or vague task description
**Action:** Use AskUserQuestion to clarify requirements before proceeding.

## Teammate Escalation

**Detection:** Teammate sends message requesting help or decision
**Action:** Review the situation, make decision or use AskUserQuestion for user input, send guidance back via SendMessage.

## Stale Review Loop

**Detection:** Developer-reviewer pair stuck (same issues 2+ times)
**Action:** Intervene via SendMessage with guidance, or escalate to user if unclear.

## Too Strict Reviewer

**Detection:** No approval after 3 iterations despite reasonable implementation
**Action:** Present situation to user, ask if should relax review standards or accept current state.

## Architectural Issues Emerge (Simple Path)

**Detection:** Code-Reviewer flags fundamental design problems
**Action:** STOP immediately, shut down team, discuss with user, consider switching to Complex Path.

## Parallel Work Has Hidden Dependencies

**Detection:** Integration review reveals unexpected dependencies between "parallel" streams
**Action:** Document the issue, instruct affected developers to fix (max 2 integration cycles), otherwise escalate to user.

## Cross-Repo Contract Mismatch

**Detection:** Integration review finds mismatched contracts (API, config, events) across repos
**Action:** Identify which repo needs adjustment, send targeted instructions to developer-reviewer pair, re-review.

## Teammate Shutdown Rejection

**Detection:** Teammate rejects shutdown request with reason
**Action:** Review their reason, either address the concern or explain why shutdown is needed, resend request.

---

# Quick Reference Checklists

## Before Starting

- [ ] Assess complexity (3+ components OR architecture OR multi-repo → Complex)
- [ ] Verify task directory exists (`dx-claude/tasks/<task-name>/`)
- [ ] Read repository guidelines (`repos/<repo-name>/CLAUDE.md`)
- [ ] Create README.md + STATUS.md
- [ ] Clarify requirements if needed (use AskUserQuestion)

## Simple Path Checklist

- [ ] Create team with TeamCreate
- [ ] Spawn developer and reviewer as teammates (SINGLE message, from dx-claude root)
- [ ] Include peer-to-peer communication instructions
- [ ] Let teammates work autonomously (no relaying messages)
- [ ] Monitor via automatic message delivery
- [ ] Wait for completion (approval or 3 iterations)
- [ ] Update STATUS.md with final state
- [ ] Gracefully shut down teammates (SendMessage type: "shutdown_request")
- [ ] Delete team with TeamDelete
- [ ] Present summary and ask user for next steps

## Complex Path Checklist

**Phase 0: Team Setup**
- [ ] Create team with TeamCreate
- [ ] Create ORIGINAL_PROMPT.md with user's request
- [ ] Initialize README.md with task overview
- [ ] Verify working in task directory worktrees

**Phase 1: Architecture**
- [ ] Spawn two architects as teammates (SINGLE message, from dx-claude root)
- [ ] Include peer-to-peer communication instructions
- [ ] Let architects collaborate autonomously (no relaying messages)
- [ ] Wait for plan approval (max 2 refinement cycles)
- [ ] Get user confirmation on plan

**Phase 2: Implementation**
- [ ] Identify work streams (⚡ parallel or 🔗 sequential)
- [ ] For multi-repo: Add 🏷️ Repository Context to prompts
- [ ] Spawn developer-reviewer pairs for each stream
- [ ] For parallel: Launch ALL pairs in SINGLE message with MULTIPLE Task calls
- [ ] Include peer-to-peer communication instructions
- [ ] Let pairs work autonomously (max 3 iterations each)
- [ ] Track iterations separately per stream

**Phase 3: Integration**
- [ ] Verify branch dependencies (source branch and PR base)
- [ ] Document dependency chain in CHANGES.md
- [ ] Run integration review
- [ ] For multi-repo: Check config/API/event contracts
- [ ] Max 2 integration fix cycles

**Phase 4: Documentation & Shutdown**
- [ ] Create CHANGES.md with comprehensive change documentation
- [ ] Update STATUS.md with final state
- [ ] Update README.md with links to all documentation
- [ ] Gracefully shut down all teammates (SendMessage type: "shutdown_request")
- [ ] Delete team with TeamDelete
- [ ] Present complete summary
- [ ] Ask user for next steps

---

# Common Failures & Fixes

## Both Paths

| Failure | Detection | Fix |
|---------|-----------|-----|
| **Wrong directory assumption** | Working in repos/ without user request | Default to task directory worktrees unless user explicitly requests repos/ |
| **Monolithic PR** | Single large PR with multiple logical changes | Split into multiple smaller PRs with clear boundaries |
| **Wrong PR base branch** | Independent PR bases on another PR's branch | Independent PRs → master, dependent PRs → parent PR's branch |
| **Missing PR dependency documentation** | CHANGES.md lacks PR dependency chain | Always document which PRs depend on which |
| **Spawned from subdirectory** | Teammates lack MCP tools | Always spawn from dx-claude root |
| **Relaying messages** | Team lead passing messages between peers | Let peers communicate directly |
| **Commenting on idle** | Team lead mentions idle state | Idle is normal (waiting for input) |
| **Skipped team creation** | Spawning teammates without team | Always create team first |
| **Early team deletion** | TeamDelete fails | Shut down teammates first |
| **Stale review loop** | Same issues 2+ times | Intervene or escalate to user |
| **Over-iteration** | Continuing past max iterations | Respect limits: 3 for Simple, 3 per stream for Complex |

## Complex Path Specific

| Failure | Detection | Fix |
|---------|-----------|-----|
| **Parallel executed sequentially** | Launched in separate messages | Use SINGLE message with MULTIPLE Task calls |
| **Cross-repo mismatch** | No integration review performed | Always run integration review for multi-repo work |
| **Wrong branch base** | Feature branch from wrong source | Verify: independent use master, dependent use their dependency |
| **Missing dependency chain** | CHANGES.md lacks branch diagram | Always document branch relationships in Phase 4 |
| **Incomplete change log** | CHANGES.md missing files/commits | List ALL modified files, commits, and PRs |
| **Missing documentation** | No CHANGES.md or ORIGINAL_PROMPT.md | Phase 0 and Phase 4 are mandatory |
| **Plan grows during refinement** | Architecture getting more complex | After 2 cycles, present both versions to user |

---

# Limits

## Simple Path
- 3 iterations maximum (Developer ↔ Reviewer cycles)
- Sequential execution only (1 developer-reviewer pair)

## Complex Path
- 2 architectural refinement cycles maximum (Architect-1 ↔ Architect-2)
- 3 iterations maximum per stream (Developer ↔ Reviewer per stream)
- 2 integration fix cycles maximum
- Parallel only for truly independent work (no shared files, no dependencies)

---

# Integration & Related Skills

**Works with:**
- STATUS.md progress tracking
- Git workflow (commit per iteration recommended)
- Pull request creation after approval
- Long-term memory storage of learnings (use after completion)
- JIRA integration (post updates to ticket)

**Related skills:**
- `create-new-skill` - for creating new skills in the system
- `jira-story-creation` - for creating JIRA stories
- `platform-backend-*` - for platform-backend specific tasks

---

# Terminology

## Team & Communication
- **Team lead**: You (orchestrator) - monitors progress, makes decisions, escalates to user
- **Teammates**: Spawned agents (developers, reviewers, architects) working autonomously
- **Peer-to-peer**: Direct communication between teammates (e.g., developer ↔ reviewer)
- **Task tool**: Launches teammates with team_name and name parameters
- **SendMessage**: Tool for teammates to communicate with each other
- **Automatic message delivery**: System delivers teammate messages to you automatically
- **Idle state**: Teammate waiting for input (normal behavior, not an error)

## Agent Types
- **Developer agent**: Uses subagent_type "developer" - implements code
- **Code-Reviewer agent**: Uses subagent_type "code-reviewer" - reviews code for quality
- **Architect agent**: Uses subagent_type "software-architect" - creates/reviews architectural plans

## Working Locations
- **Task directory**: File system folder (`dx-claude/tasks/<task-name>/`) for isolated work with git worktrees (default)
- **Main repo folders**: Direct work in `dx-claude/repos/<repo-name>/` (alternative, only if user requests)
- **Worktree**: Separate working copy of a git repository at a different path (enables multiple branches/PRs simultaneously)
- **Multiple worktrees**: Creating multiple working copies of same repository for parallel PR development

## Documentation & Progress
- **STATUS.md**: Implementation plan and progress log (updated throughout)
- **CHANGES.md**: Comprehensive change log documenting all modifications, PRs, and dependencies
- **ORIGINAL_PROMPT.md**: User's original request (Complex Path only)
- **IMPLEMENTATION_PLAN.md**: Architectural plan (Complex Path only)

## Work Organization
- **Iteration**: One complete cycle of Developer ↔ Code-Reviewer communication
- **Stream**: Independent work unit in Complex Path (can be executed in parallel)
- **⚡ Parallel**: Streams with no dependencies that can run concurrently
- **🔗 Sequential**: Streams with dependencies that must run in order
- **🏷️ Multi-repo**: Work spanning multiple repositories requiring coordination

## Pull Request Management
- **Small PR**: Pull request with single logical change (one feature/fix/refactoring)
- **PR dependency chain**: Sequence of PRs where later PRs depend on earlier ones
- **Independent PR**: PR that bases on master and has no dependencies
- **Dependent PR**: PR that bases on another PR's branch (not master)
- **PR base branch**: The branch that a PR targets for merging (master for independent, parent PR's branch for dependent)
