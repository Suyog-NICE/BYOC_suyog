---
name: "Complex Task Implementation"
description: "Architectural planning with adversarial review, then developer-reviewer cycles with parallelization"
when_to_use: "When user requests implementation of complex features requiring architectural planning, multiple components, or parallel work"
allowed-tools: "Task, AskUserQuestion, Read, Write, TodoWrite, Glob, Grep"
---

# Complex Task Implementation

## Purpose

Software Architect → Adversarial Review → Parallel Developer Work → Code Review → Integration

For complex tasks requiring architectural planning, multiple components, or parallel execution (including across multiple repositories).

## When to Use

✅ 3+ components OR architectural decisions OR multi-repo work
❌ Simple 1-2 component tasks → use task-implementation-simple

## Workflow

```
START → Complex? (3+ components/architecture/multi-repo)
  NO → task-implementation-simple
  YES ↓

Phase 0: TASK SETUP (in dx-claude/tasks/<task-name>/)
  ├─ Store ORIGINAL_PROMPT.md
  ├─ Initialize README.md
  └─ Verify working in task directory worktrees

Phase 1: ARCHITECTURE
  ├─ Architect creates IMPLEMENTATION_PLAN.md
  ├─ Adversarial review (max 2 cycles)
  └─ User confirms

Phase 2: ⚠️ PARALLELIZE?
  ├─ Independent streams? → ⚡ Parallel (SINGLE message)
  └─ Dependencies? → 🔗 Sequential

Phase 3: CODE REVIEW (max 3 iter/stream)
  └─ Review → Fix → Review

Phase 4: INTEGRATION (if parallel)
  ├─ 9a: Branch verification (source + PR base)
  └─ 9b: Cross-component/cross-repo review

Phase 5: DOCUMENTATION + SUMMARY
  ├─ Create CHANGES.md (all files/commits/PRs/branches)
  ├─ Update STATUS.md (final state)
  ├─ Update README.md (link all docs)
  └─ Present summary + Next steps
```

---

## Task Directory Structure

**All work MUST happen in**: `dx-claude/tasks/<task-name>/`

### Required Files in Task Directory

```
dx-claude/tasks/<task-name>/
├── ORIGINAL_PROMPT.md          # User's original request (Phase 0)
├── README.md                    # Task overview and links (Phase 0, updated throughout)
├── IMPLEMENTATION_PLAN.md       # Architectural plan (Phase 1)
├── STATUS.md                    # Progress tracking (throughout)
├── CHANGES.md                   # Comprehensive change log (Phase 5)
├── platform-backend/            # Git worktree (not repos/)
├── platform-domain-types/       # Git worktree (not repos/)
└── [other repo worktrees]/      # Git worktrees (not repos/)
```

### Critical Reminders

- ⚠️ **NEVER work in `dx-claude/repos/`** - only in `dx-claude/tasks/<task-name>/`
- ⚠️ **All documentation files** go in task directory root, not in repo worktrees
- ⚠️ **All code changes** happen in repo worktrees within task directory

---

## Phase 1: Architectural Planning

### Step 0: Task Directory Setup

**CRITICAL: All work must be done in task directory (`dx-claude/tasks/<task-name>/`)**

1. **Store Original Prompt**: Save the user's original request to `ORIGINAL_PROMPT.md`:
   ```markdown
   # Original Request

   Date: YYYY-MM-DD

   ## User Prompt

   [Paste user's exact request here]

   ## Additional Context

   [Any clarifications or context gathered]
   ```

2. **Initialize Task Documentation**: Create or update `README.md` with:
   - Task name/description
   - Link to JIRA (if applicable)
   - Status overview

3. **Work Location**: All implementation work happens in task directory git worktrees:
   - Use `dx-claude/tasks/<task-name>/platform-backend/` NOT `dx-claude/repos/platform-backend/`
   - Use `dx-claude/tasks/<task-name>/platform-domain-types/` etc.

### Step 1: Create Plan
Launch architect to create IMPLEMENTATION_PLAN.md **in the task directory** with: Problem Analysis, Architectural Decisions, Component Breakdown (mark ⚡/🔗), Implementation Strategy, Integration Points, Testing Strategy, Risk Assessment.

For multi-repo: Mark each stream with repository: `⚡ Stream A (platform-backend): ...`

### Step 2: Adversarial Review
Launch second architect to challenge: Completeness, Simplicity, Robustness, Dependencies, Trade-offs.

Output: `PLAN APPROVED` or `PLAN NEEDS REVISION: [issues]`

### Step 3: Refine (if needed)
Paste adversarial feedback verbatim. Max 2 cycles, then proceed.

### Step 4: User Confirmation
Present plan summary, ask to proceed.

---

## Phase 2: Implementation

### Step 5: Identify Work Streams

Check IMPLEMENTATION_PLAN.md:
- ⚡ Parallel if: No shared files, clear interfaces, independent tests, no dependencies
- 🔗 Sequential if: Any dependency exists
- 🏷️ Multi-repo if: Streams span different repos (add explicit repository context in prompts)

### Step 6: Launch Developers

**CRITICAL**: Developers must work in task directory worktrees, NOT in `repos/`

**Single-Repo:**
```
Task(subagent_type: "developer",
  prompt: "Implement [stream] per IMPLEMENTATION_PLAN.md:

  📁 Working Location: dx-claude/tasks/<task-name>/[repo]/

  Component: [specific]
  Requirements: [extract from plan]
  Focus: simple, tests, existing patterns.

  Read [repo]/CLAUDE.md for repository-specific standards.
  Do not mark complete.")
```

**Multi-Repo:**
```
Task(subagent_type: "developer",
  prompt: "Implement [stream] in [REPO]:

  🏷️ Repository Context:
  - Target Repository: [repo]
  - Working Directory: dx-claude/tasks/<task-name>/[repo]/
  - Branch: [branch]
  - NEVER work in dx-claude/repos/[repo]/

  Read [repo]/CLAUDE.md for standards
  Tests: [repo-specific command]")
```

**⚡ CRITICAL for Parallel:** SINGLE message with MULTIPLE Task calls.

---

## Phase 3: Code Review

### Step 7: Review
```
Task(subagent_type: "code-reviewer",
  prompt: "Review [stream]:
  Check: plan alignment, quality, tests, bugs.
  Output: 'APPROVED: [stream]' OR 'NEEDS_REVISION: [stream] + issues'")
```

### Step 8: Fix & Iterate
Paste feedback verbatim. Max 3 iterations per stream (track separately).

**Stop:** APPROVED found OR 3 iterations OR same issues 2+ times → escalate

---

## Phase 4: Integration Review

For parallel work, check components work together:

### Step 9a: Branch Dependency Verification

**CRITICAL: Verify all branches follow dependency chain**

For each feature branch created, verify:

1. **Source Branch Correctness**:
   ```bash
   # Check which branch was used as source (merge-base shows common ancestor)
   git -C <repo> merge-base --fork-point origin/master <feature-branch>

   # If dependent on another feature branch:
   git -C <repo> merge-base --fork-point <dependency-branch> <feature-branch>
   ```

   - Independent branches MUST be created from `origin/master`
   - Dependent branches MUST be created from their dependency branch
   - Document dependency chain in CHANGES.md

2. **GitHub PR Base Verification**:
   ```bash
   # List all PRs and verify base branch
   gh pr list --repo <owner>/<repo> --head <branch-name> --json number,baseRefName,headRefName
   ```

   - Independent branches MUST target `master` as base in GitHub PR
   - Dependent branches MUST target their dependency branch as base
   - If PR not created yet, document expected base branch for each PR

3. **Dependency Chain Documentation**:
   Create dependency diagram in CHANGES.md:
   ```
   ## Branch Dependency Chain

   master
   ├─ feature/stream-a (independent) → PR to master
   └─ feature/stream-b (independent) → PR to master

   OR for dependent branches:

   master
   └─ feature/foundation
      └─ feature/dependent-on-foundation → PR to feature/foundation
         └─ feature/dependent-on-both → PR to feature/dependent-on-foundation
   ```

**Output**: `BRANCH_VERIFICATION_PASSED` or `BRANCH_ISSUES: [list mismatches]`

### Step 9b: Component Integration

**Single-Repo:**
```
Check: Integration points, conflicts, completeness, testing
Output: 'INTEGRATION APPROVED' or 'INTEGRATION ISSUES: [list]'
```

**Multi-Repo:**
```
Check: Configuration contracts (variable names/types match),
       API contracts (endpoints/formats align),
       Event contracts (payload structures),
       Environment coverage (all envs configured),
       Deployment order (documented/order-independent),
       Branch dependencies (verified in Step 9a)
Output: 'CROSS_REPO_INTEGRATION_APPROVED' or 'CROSS_REPO_ISSUES: [list]'
```

Max 2 integration fix cycles.

---

## Phase 5: Termination & Documentation

### Step 10: Document All Changes

**CRITICAL: Create comprehensive documentation in task directory**

1. **Create CHANGES.md** in task directory with:
   ```markdown
   # Implementation Changes

   ## Summary
   [Brief overview of what was implemented]

   ## Branch Dependency Chain

   [Document branch structure and dependencies - see Phase 4 Step 9a for format]

   Example:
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
   - **Unit Tests**: [pass/fail status]
   - **Integration Tests**: [if run]
   - **Manual Testing**: [what was tested manually]

   ## Code Review Iterations
   - Stream A: [number] iterations
   - Stream B: [number] iterations
   - Integration Review: [status]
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

2. **Update STATUS.md**: Mark all completed phases and document final state

3. **Update README.md**: Add links to:
   - ORIGINAL_PROMPT.md
   - IMPLEMENTATION_PLAN.md
   - CHANGES.md
   - Pull request URLs

### Step 11: Present Summary

Present to user: Architectural highlights, work streams (with repos if multi-repo), iterations per stream, review status, files changed (grouped by repo), test results, documentation location.

Use AskUserQuestion for next steps.

---

## Quick Reference

### Before
- [ ] Task complex enough (3+ components OR architecture OR multi-repo)
- [ ] Create TODO for all phases
- [ ] User confirms wants architectural planning
- [ ] **Working in task directory** (`dx-claude/tasks/<task-name>/`)
- [ ] **Create ORIGINAL_PROMPT.md** with user's request
- [ ] **Initialize README.md** with task overview

### During Architecture
- [ ] Architect creates plan with ⚡/🔗 markers
- [ ] Adversarial review finds issues
- [ ] Max 2 refinement cycles
- [ ] User confirms plan

### During Implementation
- [ ] For multi-repo: Add 🏷️ Repository Context to prompts
- [ ] For parallel: Launch in SINGLE message
- [ ] Track iterations separately per stream
- [ ] Max 3 iterations per stream

### During Integration
- [ ] **Verify branch dependencies** (Step 9a: source branch and PR base)
- [ ] **Document dependency chain** in CHANGES.md
- [ ] Run integration review for parallel work (Step 9b)
- [ ] For multi-repo: Check config/API/event contracts
- [ ] Max 2 integration fix cycles

### After
- [ ] **Create CHANGES.md** with comprehensive change documentation
- [ ] **Update STATUS.md** with final state
- [ ] **Update README.md** with links to all documentation
- [ ] Complete summary (architecture → review → results → documentation)
- [ ] Ask user next steps

---

## Common Failures & Fixes

**Parallel executed sequentially:** Launched in separate messages → Use SINGLE message

**Cross-repo mismatch:** No integration review → Always run integration review for multi-repo work

**Stuck in review:** Same issues 2+ times → Escalate to user

**Over-engineered:** Plan grows in refinement → After 2 cycles, present both versions to user

**Working in wrong directory:** Code changes in `dx-claude/repos/` → Always work in `dx-claude/tasks/<task-name>/`

**Missing documentation:** No CHANGES.md or ORIGINAL_PROMPT.md → Phase 0 and Phase 5 are mandatory

**Incomplete change log:** CHANGES.md missing files/commits → List ALL modified files, commits, and PRs

**Wrong branch base:** Feature branch created from wrong source or PR targets wrong base → Verify in Step 9a that independent branches use master and dependent branches use their dependency

**Missing dependency chain:** CHANGES.md lacks branch dependency diagram → Always document branch relationships in Phase 5

---

## Limits

- 2 architectural refinement cycles max
- 3 iterations max per stream (separate counts)
- 2 integration fix cycles max
- Parallel only for truly independent work

**Complexity threshold:** Use this for 3+ components/architectural decisions, otherwise use task-implementation-simple.
