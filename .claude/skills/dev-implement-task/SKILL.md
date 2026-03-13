---
name: "dev-implement-task"
description: "Team-based adaptive implementation workflow with peer-to-peer communication - from simple dev-review cycles to complex multi-repo parallel work with architecture"
when_to_use: "When user requests implementation of features, bug fixes, or refactoring - automatically adapts from simple review cycles to complex architectural planning based on task needs"
allowed-tools: "Task, TeamCreate, TeamDelete, SendMessage, AskUserQuestion, Read, Write, TodoWrite, Glob, Grep"
---

# Implement Task

**Single entry point for all implementation work** using coordinated agent teams - automatically adapts based on complexity.

> **Supporting files** (read when needed):
> - `skills/dev-implement-task/SIMPLE_PATH.md` — Simple Path full workflow
> - `skills/dev-implement-task/COMPLEX_PATH.md` — Complex Path full workflow
> - `skills/dev-implement-task/AGENT_PROMPTS.md` — Agent spawn prompt templates
> - `skills/dev-implement-task/REFERENCE.md` — Rules, edge cases, checklists, common failures, terminology

---

## Decision Tree

```
START → Assess Complexity
  │
  ├─ Simple Path (1-2 components, straightforward)
  │   └─ Team Setup → Developer ↔ Code-Reviewer (peer-to-peer) → Iterate (max 3) → Team Shutdown
  │
  └─ Complex Path (3+ components OR architecture OR multi-repo)
      └─ Team Setup → Architect-1 ↔ Architect-2 (peer-to-peer) →
         Parallel/Sequential Dev ↔ Reviewers → Integration → Team Shutdown
```

### Team Communication Pattern

**Peer-to-Peer (not via team lead):**
- 👥 Developer ↔ Code-Reviewer communicate directly
- 🏗️ Architect-1 ↔ Architect-2 communicate directly
- 📊 Team lead monitors via automatic message delivery (no manual checking)
- ⚡ Team lead only intervenes for escalations or user decisions

---

## Step 0: Assess Complexity & Choose Path

**Answer these questions:**

1. Does this require 3 or more components?
2. Does this need architectural decisions?
3. Does this span multiple repositories?
4. Would parallel work streams significantly improve efficiency?

**If ANY is YES** → Read and follow **`skills/dev-implement-task/COMPLEX_PATH.md`**
**If ALL are NO** → Read and follow **`skills/dev-implement-task/SIMPLE_PATH.md`**

**When uncertain:** Start with Simple Path. If architectural issues emerge during first review iteration, escalate to user and suggest switching to Complex Path.

**Examples:**
- "Add user preferences API endpoint" → **Simple**
- "Fix validation bug in checkout" → **Simple**
- "Implement cross-service user sync with cache layer" → **Complex**
- "Add feature toggle across platform-backend and platform-domain-types" → **Complex**

---

## Shared Prerequisites (Both Paths)

Complete these before starting either path:

### 1. Working Directory Strategy

**Default: Task Directory with Git Worktrees**
- **Preferred approach**: Work in task directory with git worktrees: `dx-claude/tasks/<task-name>/`
- Provides isolation and enables multiple PRs in parallel for same repository
- If not in task directory, inform user one must be created first

**Alternative: Main Repository Folders**
- **Only if user explicitly requests**: Work directly in `dx-claude/repos/<repo-name>/`
- **Trade-off**: Cannot work on multiple PRs for same repository simultaneously

**When user doesn't specify**: Default to task directory with worktrees.

### 2. Repository Guidelines
- Read `repos/<repo-name>/CLAUDE.md` for coding standards and patterns
- Note any repository-specific requirements before implementation

### 3. Task Documentation
- Create `README.md` with task description, JIRA details, requirements, acceptance criteria
- Create `STATUS.md` with initial implementation plan

### 4. Requirements Clarity
- If task is vague, use AskUserQuestion to clarify before proceeding
- Confirm approach with user if uncertain about complexity path

### 5. Pull Request Structuring

**Keep PRs Small and Logically Structured:**
- Each PR should represent a single logical change (one feature, one fix, one refactoring)
- Large tasks should be split into multiple PRs with clear dependency chains

**PR Base Branch Management:**
- **Independent PRs**: Base on `master`
- **Dependent PRs**: Base on the parent PR's branch
- Example: PR1 (base: master) → PR2 (base: PR1's branch) → PR3 (base: PR2's branch)

**Examples:**
- Task: "Add user authentication with email verification"
  - PR1: Add user authentication endpoints (base: master)
  - PR2: Add email verification service (base: master, independent)
  - PR3: Integrate email verification with auth (base: PR1's branch, depends on PR1)

- Task: "Refactor payment processing"
  - PR1: Extract payment validators (base: master)
  - PR2: Refactor payment processor to use validators (base: PR1's branch, depends on PR1)
  - PR3: Add comprehensive tests (base: PR2's branch, depends on PR2)

---

Read **`skills/dev-implement-task/REFERENCE.md`** for rules, edge cases, and checklists that apply to both paths.
