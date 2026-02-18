# Phase-by-Phase Implementation Guide

This document provides detailed step-by-step instructions for each phase of the complex task implementation workflow.

**Quick Links:**
- [Phase 0: Team & Task Setup](#phase-0-team--task-setup)
- [Phase 1: Architecture](#phase-1-architectural-planning)
- [Phase 2: Implementation](#phase-2-implementation)
- [Phase 3: Code Review](#phase-3-code-review)
- [Phase 4: Integration](#phase-4-integration-review)
- [Phase 5: Cleanup & Documentation](#phase-5-cleanup--documentation)

---

## Phase 0: Team & Task Setup

### Step 0: Create Team and Initialize Task List

**CRITICAL: All work must be done in task directory (`dx-claude/tasks/<task-name>/`)**

#### 1. Create Team

```
TeamCreate(
  team_name: "task-impl-<task-name>",
  description: "Complex task implementation team for <task-name>",
  agent_type: "team-lead"
)
```

#### 2. Create Phase Tasks

```
TaskCreate(
  subject: "Phase 1: Create architectural plan",
  description: "Architect creates IMPLEMENTATION_PLAN.md with:
  - Problem Analysis
  - Architectural Decisions
  - Component Breakdown (mark ⚡ parallel / 🔗 sequential)
  - Implementation Strategy
  - Integration Points
  - Testing Strategy
  - Risk Assessment

  For multi-repo: Mark each stream with repository",
  activeForm: "Creating architectural plan"
)

TaskCreate(
  subject: "Phase 1: Adversarial review of plan",
  description: "Second architect challenges plan on:
  - Completeness
  - Simplicity
  - Robustness
  - Dependencies
  - Trade-offs

  Output: PLAN APPROVED or PLAN NEEDS REVISION: [issues]",
  activeForm: "Reviewing architectural plan"
)

# Don't create implementation/review tasks yet -
# create dynamically after plan is approved
```

#### 3. Store Original Prompt

Save the user's original request to `ORIGINAL_PROMPT.md`:

```markdown
# Original Request

Date: YYYY-MM-DD

## User Prompt

[Paste user's exact request here]

## Additional Context

[Any clarifications or context gathered]
```

#### 4. Initialize Task Documentation

Create or update `README.md` with:
- Task name/description
- Link to JIRA (if applicable)
- Team name: `task-impl-<task-name>`
- Status overview

#### 5. Update STATUS.md

Add team information:

```markdown
# Task Status

## Team Information
- Team Name: task-impl-<task-name>
- Team Lead: [your agent name]
- Created: YYYY-MM-DD

## Phase Progress
- [ ] Phase 0: Team Setup (CURRENT)
- [ ] Phase 1: Architecture
- [ ] Phase 2: Implementation
- [ ] Phase 3: Code Review
- [ ] Phase 4: Integration
- [ ] Phase 5: Cleanup

## Active Team Members
[Will be updated as agents join]
```

---

## Phase 1: Architectural Planning

### Step 1: Spawn Architect

**Launch architect as team member.**

See [AGENT_TEMPLATES.md](AGENT_TEMPLATES.md#architect-template) for the complete spawn prompt.

**Key points:**
- Use `team_name: "task-impl-<task-name>"`
- Agent must claim task #1 via TaskUpdate
- Agent sends completion via SendMessage
- Team lead waits for message (do NOT poll)

### Step 2: Spawn Adversarial Reviewer

**After receiving architect's completion message**, spawn adversarial reviewer.

See [AGENT_TEMPLATES.md](AGENT_TEMPLATES.md#adversarial-reviewer-template) for the complete spawn prompt.

**Key points:**
- Use `team_name: "task-impl-<task-name>"`
- Agent must claim task #2 via TaskUpdate
- Agent sends verdict via SendMessage
- Team lead waits for message

### Step 3: Refine (if needed)

If reviewer says PLAN NEEDS REVISION:

1. Read feedback from reviewer's message
2. Send feedback to architect:
   ```
   SendMessage(
     type: "message",
     recipient: "architect",
     summary: "Plan needs revision",
     content: "[Paste reviewer's feedback verbatim]"
   )
   ```
3. Architect revises IMPLEMENTATION_PLAN.md
4. Architect sends completion message
5. Reviewer re-reviews
6. **Max 2 cycles**, then proceed regardless

### Step 4: User Confirmation

Present plan summary to user with AskUserQuestion. Key points:
- Number of streams and their types (⚡/🔗)
- Repositories involved (if multi-repo)
- Key architectural decisions
- Estimated complexity

Ask user to confirm before proceeding to implementation.

---

## Phase 2: Implementation

### Step 5: Identify Work Streams and Create Tasks

**After user approves plan:**

#### 1. Read IMPLEMENTATION_PLAN.md

Extract all streams identified in the plan.

#### 2. For each stream, create a task

```
TaskCreate(
  subject: "Implement Stream A: [component name]",
  description: "Repository: [repo name]
  Branch: feature/[branch-name]
  Working Directory: dx-claude/tasks/<task-name>/[repo]/

  Requirements:
  [Extract from IMPLEMENTATION_PLAN.md]

  Acceptance Criteria:
  - Code follows repository standards (read [repo]/CLAUDE.md)
  - All tests pass
  - Commits have clear messages
  - Branch ready for PR

  Focus: Simple implementation, test coverage, existing patterns",
  activeForm: "Implementing Stream A"
)
```

#### 3. Set task dependencies if needed

```
# If Stream B depends on Stream A:
TaskUpdate(
  taskId: "[stream-b-task-id]",
  addBlockedBy: ["[stream-a-task-id]"]
)
```

#### 4. Determine parallel vs sequential

- ⚡ Parallel if: No shared files, clear interfaces, independent tests, no dependencies
- 🔗 Sequential if: Any dependency exists (reflected in task blockedBy)

### Step 6: Spawn Developers

**CRITICAL**: Developers must work in task directory worktrees, NOT in `repos/`

**For each stream, spawn a developer.**

See [AGENT_TEMPLATES.md](AGENT_TEMPLATES.md#developer-template) for the complete spawn prompt.

**⚡ CRITICAL for Parallel Work:**

If streams are marked ⚡ (parallel), launch ALL developers in SINGLE message with MULTIPLE Task calls:

```
# Launch dev-stream-a, dev-stream-b, dev-stream-c all in ONE message
# with multiple Task tool invocations
```

**🔗 For Sequential Work:**

Launch one developer at a time, wait for SendMessage completion before launching next.

**Team lead monitors via:**
- TaskList (see progress of all streams)
- SendMessage (receive updates, questions, completion notices)

---

## Phase 3: Code Review

### Step 7: Create Review Tasks

**After each stream completes (via SendMessage from developer):**

```
TaskCreate(
  subject: "Code review: Stream A",
  description: "Review implementation of Stream A

  Location: dx-claude/tasks/<task-name>/[repo]/
  Branch: feature/[branch-name]
  Files: [list from developer's completion message]

  Check:
  - Alignment with IMPLEMENTATION_PLAN.md
  - Code quality and patterns
  - Test coverage
  - Security issues
  - Repository standards compliance

  Output: APPROVED or NEEDS_REVISION with specific, actionable issues

  Max 3 iterations for this stream",
  activeForm: "Reviewing Stream A code"
)
```

### Step 8: Spawn Reviewers and Enable Dev ↔ Reviewer Communication

**For each stream needing review**, spawn a reviewer.

See [AGENT_TEMPLATES.md](AGENT_TEMPLATES.md#code-reviewer-template) for the complete spawn prompt.

**Team lead monitors:**
- TaskList (see review progress)
- SendMessage (escalations, approvals)
- Does NOT need to be in dev ↔ reviewer loop

**Stop conditions per stream:**
- APPROVED received
- 3 iterations reached → escalate to user
- Same issues 2+ times → escalate to user

---

## Phase 4: Integration Review

**For parallel work, verify components work together.**

### Step 9: Create Integration Tasks

```
TaskCreate(
  subject: "Verify branch dependencies",
  description: "Check all branches follow dependency chain:

  For each feature branch:
  1. Verify source branch (merge-base)
  2. Verify GitHub PR base branch
  3. Document dependency chain

  Output: BRANCH_VERIFICATION_PASSED or BRANCH_ISSUES: [list]",
  activeForm: "Verifying branch dependencies"
)

TaskCreate(
  subject: "Cross-component integration review",
  description: "Verify components work together:

  Single-Repo:
  - Integration points work
  - No conflicts
  - Complete implementation
  - Integration tests pass

  Multi-Repo:
  - Configuration contracts match
  - API contracts align
  - Event contracts correct
  - All environments configured
  - Deployment order documented

  Output: INTEGRATION_APPROVED or INTEGRATION_ISSUES: [list]",
  activeForm: "Reviewing integration"
)
```

### Step 9a: Branch Dependency Verification

**Team lead performs (or can spawn integrator).**

**CRITICAL: Verify all branches follow dependency chain**

For each feature branch created, verify:

#### 1. Source Branch Correctness

```bash
# Check which branch was used as source
git -C <repo> merge-base --fork-point origin/master <feature-branch>

# If dependent on another feature branch:
git -C <repo> merge-base --fork-point <dependency-branch> <feature-branch>
```

- Independent branches MUST be created from `origin/master`
- Dependent branches MUST be created from their dependency branch
- Document dependency chain

#### 2. GitHub PR Base Verification

```bash
# List all PRs and verify base branch
gh pr list --repo <owner>/<repo> --head <branch-name> --json number,baseRefName,headRefName
```

- Independent branches MUST target `master` as base in GitHub PR
- Dependent branches MUST target their dependency branch as base
- If PR not created yet, document expected base branch

#### 3. Update task status and document results

```
TaskUpdate(taskId: "[verify-branches-task]", status: "completed")
```

**Output**: `BRANCH_VERIFICATION_PASSED` or `BRANCH_ISSUES: [list mismatches]`

### Step 9b: Component Integration

**Team lead performs (or can spawn integrator).**

#### Single-Repo

```
Check:
- Integration points work correctly
- No merge conflicts
- Complete implementation (no TODOs)
- Integration tests pass (if applicable)

Output: 'INTEGRATION APPROVED' or 'INTEGRATION ISSUES: [list]'
```

#### Multi-Repo

```
Check:
- Configuration contracts (variable names/types match across repos)
- API contracts (endpoints/formats align)
- Event contracts (payload structures match)
- Environment coverage (all envs configured)
- Deployment order (documented or order-independent)
- Branch dependencies (verified in Step 9a)

Output: 'CROSS_REPO_INTEGRATION_APPROVED' or 'CROSS_REPO_ISSUES: [list]'
```

#### Max 2 integration fix cycles

If issues found:
1. SendMessage to relevant developers with issues
2. Developers fix
3. Re-verify
4. After 2 cycles, escalate to user if still issues

```
TaskUpdate(taskId: "[integration-review-task]", status: "completed")
```

---

## Phase 5: Cleanup & Documentation

### Step 10: Document All Changes

**CRITICAL: Create comprehensive documentation in task directory**

#### 1. Create CHANGES.md

In task directory with:

```markdown
# Implementation Changes

## Summary
[Brief overview of what was implemented]

## Branch Dependency Chain

[Document branch structure and dependencies]

Example for independent branches:
```
master
├─ feature/stream-a (independent) → PR to master
└─ feature/stream-b (independent) → PR to master
```

OR for dependent branches:
```
master
└─ feature/foundation
   └─ feature/dependent → PR to feature/foundation
```

## Repositories Modified
### platform-backend
- **Files Changed**: [list all modified files with paths]
- **Files Added**: [list all new files]
- **Files Deleted**: [list all deleted files]
- **Branch**: [feature branch name]
- **Source Branch**: [master or dependency branch]
- **PR Base Branch**: [master or dependency branch]
- **Commits**: [list commit SHAs and messages]

### platform-domain-types (if applicable)
- [same structure as above]

[repeat for each repository touched]

## Test Results
- **Unit Tests**: [pass/fail status per stream]
- **Integration Tests**: [if run]
- **Manual Testing**: [what was tested manually]

## Code Review Iterations
- Stream A: [number] iterations - [APPROVED]
- Stream B: [number] iterations - [APPROVED]
- Integration Review: [PASSED/ISSUES]
- Branch Verification: [PASSED/ISSUES]

## Pull Requests Created
- platform-backend: [PR URL or "not yet created"] - Base: [branch name]
- platform-domain-types: [PR URL or "not yet created"] - Base: [branch name]

## Known Issues / TODOs
- [Any remaining tasks or known limitations]

## Deployment Notes
- [Any special deployment considerations]
- [Order of deployment if multi-repo]
- [Branch merge order if dependent branches]
```

#### 2. Update STATUS.md

Mark all completed phases, document final team state

#### 3. Update README.md

Add links to:
- ORIGINAL_PROMPT.md
- IMPLEMENTATION_PLAN.md
- CHANGES.md
- Pull request URLs
- Team information

### Step 11: Team Shutdown

**Graceful shutdown of all team members.**

#### 1. Read team config to get all members

```
Read("~/.claude/teams/task-impl-<task-name>/config.json")
```

Extract all member names from config.

#### 2. Send shutdown requests to all members

```
For each member (architect, adversarial-reviewer, dev-stream-a, reviewer-stream-a, etc.):

SendMessage(
  type: "shutdown_request",
  recipient: "[member-name]",
  content: "All work complete. Thank you for your contributions!"
)
```

#### 3. Wait for shutdown approvals

- Agents respond with shutdown_response
- If agent rejects, investigate why
- Max wait: 2 minutes per agent

#### 4. Delete team

```
TeamDelete()  # Removes team and task directories
```

### Step 12: Present Summary to User

Present comprehensive summary:

**Architectural Highlights:**
- Key decisions made
- Number of components implemented

**Work Streams** (with repos if multi-repo):
- Stream A (repo): [component] - [N iterations] - APPROVED
- Stream B (repo): [component] - [N iterations] - APPROVED

**Review Status:**
- All streams approved
- Integration verified
- Branch dependencies correct

**Files Changed** (grouped by repo):
- platform-backend: [N] files changed, [N] added
- platform-domain-types: [N] files changed

**Test Results:**
- All unit tests passed
- Integration checks completed

**Documentation:**
- Location: dx-claude/tasks/<task-name>/
- IMPLEMENTATION_PLAN.md: Architectural decisions
- CHANGES.md: Complete change log
- STATUS.md: Final team state

**Next Steps** (use AskUserQuestion):
- Create pull requests?
- Run additional tests?
- Deploy to environment?
- Archive task directory?

---

**End of Phase Guide**

For agent spawn templates, see [AGENT_TEMPLATES.md](AGENT_TEMPLATES.md).
For checklists and troubleshooting, see [REFERENCE.md](REFERENCE.md).
