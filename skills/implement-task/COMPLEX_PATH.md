# Complex Path

**Pattern:** Team Setup → Architect-1 ↔ Architect-2 (peer-to-peer) → Parallel/Sequential Dev ↔ Reviewers → Integration → Team Shutdown

Use for multi-component work requiring architectural planning, parallel execution, or multi-repo coordination.

> **Agent Prompt Templates**: See `skills/implement-task/AGENT_PROMPTS.md` for full spawn prompts.

---

## Task Directory Structure

**Default: Work in task directory with git worktrees**: `dx-claude/tasks/<task-name>/`

### Required Files

```
dx-claude/tasks/<task-name>/
├── ORIGINAL_PROMPT.md               # User's original request (Phase 0)
├── README.md                         # Task overview and links (Phase 0, updated throughout)
├── IMPLEMENTATION_PLAN.md            # Architectural plan (Phase 1)
├── STATUS.md                         # Progress tracking (throughout)
├── CHANGES.md                        # Comprehensive change log (Phase 4)
├── platform-backend/                 # Git worktree for main PR
├── platform-backend-pr2/             # Git worktree for second PR (if splitting work)
├── platform-domain-types/            # Git worktree (not repos/)
└── [other repo worktrees]/           # Git worktrees (not repos/)
```

### Multiple PRs in Same Repository

**When to split into multiple PRs:**
- Large changes that would be hard to review as one PR
- Logically separable components (e.g., validators separate from business logic)
- Independent changes that can merge separately
- Foundation changes that other PRs build upon

**How to create multiple worktrees for same repository:**
```bash
# First PR worktree (already exists from task setup)
# dx-claude/tasks/<task-name>/platform-backend/

# Create second worktree for independent PR
git -C repos/platform-backend worktree add ../tasks/<task-name>/platform-backend-pr2 -b feature/second-pr origin/master

# Create third worktree for dependent PR (builds on first PR)
git -C repos/platform-backend worktree add ../tasks/<task-name>/platform-backend-pr3 -b feature/third-pr feature/first-pr
```

### Critical Reminders

- ⚠️ **Default: Use task directory worktrees** (`dx-claude/tasks/<task-name>/`)
- ⚠️ **Alternative: Work in `dx-claude/repos/`** only if user explicitly requests it
- ⚠️ **All documentation files** go in task directory root, not in repo worktrees
- ⚠️ **All code changes** happen in repo worktrees within task directory (or repos/ if requested)

---

## Phase 0: Team Setup & Task Documentation

### Step 0a: Create Implementation Team

```
TeamCreate(
  team_name: "implement-<task-name>",
  description: "Complex implementation: [brief task description]",
  agent_type: "team-lead"
)
```

This creates:
- Team directory at `~/.claude/teams/implement-<task-name>/`
- Task list at `~/.claude/tasks/implement-<task-name>/`
- Shared coordination structure for all teammates

### Step 0b: Store Original Prompt

Save the user's original request to `ORIGINAL_PROMPT.md`:
```markdown
# Original Request

Date: YYYY-MM-DD

## User Prompt

[Paste user's exact request here]

## Additional Context

[Any clarifications or context gathered]
```

### Step 0c: Initialize Task Documentation

Create or update `README.md` with:
- Task name/description
- Link to JIRA (if applicable)
- Status overview
- Team structure

---

## Phase 1: Architectural Planning (Peer-to-Peer)

**Two architects collaborate directly to create and review the implementation plan.**

### Step 1: Spawn Two Architects as Teammates

**CRITICAL**: Spawn both in SINGLE message with MULTIPLE Task calls from **dx-claude root directory**.

Use the **Architect-Planner** and **Architect-Reviewer** templates from `skills/implement-task/AGENT_PROMPTS.md`.

Fill in placeholders:
- `[task description]` — what to plan
- `[task-name]` — task directory name

```
Task(subagent_type: "software-architect",
  team_name: "implement-<task-name>",
  name: "architect-planner",
  prompt: "[Architect-Planner template from AGENT_PROMPTS.md]")

Task(subagent_type: "software-architect",
  team_name: "implement-<task-name>",
  name: "architect-reviewer",
  prompt: "[Architect-Reviewer template from AGENT_PROMPTS.md]")
```

### Step 2: Monitor Architectural Review

**You are the team lead.** Wait for architects to collaborate autonomously.

When architects report plan approval, proceed to user confirmation.

### Step 3: User Confirmation

Present plan summary to user, ask to confirm before proceeding to implementation.

---

## Phase 2: Implementation (Peer-to-Peer Dev & Review)

### Step 4: Identify Work Streams

Check IMPLEMENTATION_PLAN.md:

**⚡ Parallel if:**
- No shared files between streams
- Clear interfaces defined
- Independent tests
- No dependencies between streams

**🔗 Sequential if:**
- Any dependency exists
- Shared file modifications
- One stream builds on another

**🏷️ Multi-repo if:**
- Streams span different repositories
- Add explicit repository context in prompts

### Step 5: Spawn Developer-Reviewer Pairs for Each Stream

**CRITICAL**: For parallel streams, spawn ALL pairs in SINGLE message with MULTIPLE Task calls.

Use the **Developer Stream** and **Reviewer Stream** templates from `skills/implement-task/AGENT_PROMPTS.md`.

Fill in placeholders:
- `[Stream description]` — extract from IMPLEMENTATION_PLAN.md
- `[task-name]` — task directory name
- `[repo]` — target repository
- `[branch-name]` — feature branch to use
- `[x]` — stream identifier (a, b, c...)

```
# Stream A: Developer + Reviewer
Task(subagent_type: "developer",
  team_name: "implement-<task-name>",
  name: "developer-stream-a",
  prompt: "[Developer Stream template from AGENT_PROMPTS.md, x=a]")

Task(subagent_type: "code-reviewer",
  team_name: "implement-<task-name>",
  name: "reviewer-stream-a",
  prompt: "[Reviewer Stream template from AGENT_PROMPTS.md, x=a]")

# Repeat for Stream B, Stream C, etc. if parallel
# All spawned in SAME message for parallel execution
```

### Step 6: Monitor Implementation Progress

**You are the team lead.** Wait for developer-reviewer pairs to work autonomously.

**DO:**
- Monitor automatic message delivery from teammates
- Track iterations separately for each stream
- Only intervene for escalations or user decisions

**DON'T:**
- Relay messages between developer and reviewer (they communicate directly)
- Comment on idle state (normal behavior)
- Interrupt autonomous work

---

## Phase 3: Integration Review

When all streams report completion:

### Step 7: Branch Dependency Verification

**CRITICAL: Verify all branches follow dependency chain**

For each feature branch created:

1. **Source Branch Correctness:**
   ```bash
   # Check which branch was used as source (merge-base shows common ancestor)
   git -C <repo> merge-base --fork-point origin/master <feature-branch>

   # If dependent on another feature branch:
   git -C <repo> merge-base --fork-point <dependency-branch> <feature-branch>
   ```

   - Independent branches MUST be created from `origin/master`
   - Dependent branches MUST be created from their dependency branch
   - Document dependency chain in CHANGES.md

2. **GitHub PR Base Verification:**
   ```bash
   # List all PRs and verify base branch
   gh pr list --repo <owner>/<repo> --head <branch-name> --json number,baseRefName,headRefName
   ```

   - Independent branches MUST target `master` as base in GitHub PR
   - Dependent branches MUST target their dependency branch as base

3. **Dependency Chain Documentation:**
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
   ```

**Output**: `BRANCH_VERIFICATION_PASSED` or `BRANCH_ISSUES: [list mismatches]`

### Step 8: Component Integration Review

**Single-Repo Integration:**
```
Check:
- Integration points (components interact correctly)
- Conflicts (no file conflicts or logic conflicts)
- Completeness (all plan requirements met)
- Testing (integration tests pass)

Output: 'INTEGRATION APPROVED' or 'INTEGRATION ISSUES: [list]'
```

**Multi-Repo Integration:**
```
Check:
- Configuration contracts (variable names/types match across repos)
- API contracts (endpoints/formats align)
- Event contracts (payload structures match)
- Environment coverage (all environments configured)
- Deployment order (documented or order-independent)
- Branch dependencies (verified in Step 7)

Output: 'CROSS_REPO_INTEGRATION_APPROVED' or 'CROSS_REPO_ISSUES: [list]'
```

Max 2 integration fix cycles. If issues found, send specific instructions to affected developer-reviewer pairs.

---

## Phase 4: Documentation & Team Shutdown

### Step 9a: Document All Changes

**CRITICAL: Create comprehensive documentation in task directory**

1. **Create CHANGES.md** in task directory with:
   ```markdown
   # Implementation Changes

   ## Summary
   [Brief overview of what was implemented]

   ## Branch Dependency Chain
   [Document branch structure - see Phase 3 Step 7 for format]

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

   ## Test Results
   - **Unit Tests**: [pass/fail status]
   - **Integration Tests**: [if run]

   ## Code Review Iterations
   - Stream A: [number] iterations
   - Stream B: [number] iterations
   - Integration Review: [status]
   - Branch Verification: [PASSED/ISSUES]

   ## Pull Requests Created
   - platform-backend: [PR URL] - Base: [branch name]
   - platform-domain-types: [PR URL] - Base: [branch name]

   ## Known Issues / TODOs
   - [Any remaining tasks or known limitations]

   ## Deployment Notes
   - [Special deployment considerations]
   - [Order of deployment if multi-repo]
   ```

2. **Update STATUS.md**: Mark all completed phases and document final state

3. **Update README.md**: Add links to all documentation

### Step 9b: Gracefully Shut Down Team

**CRITICAL**: Shut down all teammates before deleting team:

```
# Send shutdown requests to architects
SendMessage(type: "shutdown_request", recipient: "architect-planner", content: "Planning complete, shutting down. Thank you!")
SendMessage(type: "shutdown_request", recipient: "architect-reviewer", content: "Review complete, shutting down. Thank you!")

# Send shutdown requests to developer-reviewer pairs
SendMessage(type: "shutdown_request", recipient: "developer-stream-a", content: "Implementation complete, shutting down. Thank you!")
SendMessage(type: "shutdown_request", recipient: "reviewer-stream-a", content: "Review complete, shutting down. Thank you!")

# Repeat for all streams
```

Wait for all shutdown responses (teammates will approve and exit).

### Step 9c: Delete Team

After all teammates have shut down:

```
TeamDelete()
```

### Step 9d: Present Summary to User

Present to user:
- Architectural highlights
- Work streams (with repos if multi-repo)
- Iterations per stream
- Review status
- Files changed (grouped by repo)
- Test results
- Documentation location

Use AskUserQuestion for next steps.
