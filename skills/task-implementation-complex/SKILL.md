---
name: "Complex Task Implementation (Team-Based)"
description: "Team-coordinated architectural planning with adversarial review, parallel developer work, and formal communication"
when_to_use: "When user requests implementation of complex features requiring architectural planning, multiple components, or parallel work"
allowed-tools: "Task, TeamCreate, TeamDelete, TaskCreate, TaskUpdate, TaskList, SendMessage, AskUserQuestion, Read, Write, TodoWrite, Glob, Grep"
---

# Complex Task Implementation (Team-Based)

## Purpose

Team-coordinated implementation: Architect → Adversarial Review → Parallel Developer Work → Code Review → Integration

For complex tasks requiring architectural planning, multiple components, or parallel execution (including across multiple repositories).

## When to Use

✅ 3+ components OR architectural decisions OR multi-repo work
❌ Simple 1-2 component tasks → use task-implementation-simple

## Workflow Overview

```
START → Complex? (3+ components/architecture/multi-repo)
  NO → task-implementation-simple
  YES ↓

Phase 0: TEAM & TASK SETUP (in dx-claude/tasks/<task-name>/)
  ├─ TeamCreate("task-impl-<task-name>")
  ├─ TaskCreate for all phases
  ├─ Store ORIGINAL_PROMPT.md
  ├─ Initialize README.md
  └─ Update STATUS.md with team info

Phase 1: ARCHITECTURE (team-coordinated)
  ├─ Spawn architect (joins team, claims task)
  ├─ Wait for SendMessage (plan complete)
  ├─ Spawn adversarial-reviewer (joins team, claims task)
  ├─ Wait for SendMessage (verdict)
  ├─ Max 2 refinement cycles
  └─ User confirms

Phase 2: IMPLEMENTATION (team-coordinated)
  ├─ Create stream tasks dynamically from plan
  ├─ Spawn developers (join team, claim tasks)
  │   ⚡ Parallel: SINGLE message with MULTIPLE Task calls
  │   🔗 Sequential: One at a time
  └─ Wait for SendMessage completions

Phase 3: CODE REVIEW (team-coordinated)
  ├─ Create review tasks for each stream
  ├─ Spawn reviewers (join team, claim tasks)
  ├─ Reviewers ↔ Developers communicate directly via SendMessage
  ├─ Max 3 iterations per stream
  └─ Wait for SendMessage verdicts

Phase 4: INTEGRATION (team-coordinated)
  ├─ Create integration verification tasks
  ├─ Team lead performs checks (or spawns integrator)
  ├─ 9a: Branch dependency verification
  ├─ 9b: Cross-component/cross-repo review
  └─ Document results

Phase 5: CLEANUP & DOCUMENTATION
  ├─ Create CHANGES.md (all files/commits/PRs/branches)
  ├─ Update STATUS.md (final state)
  ├─ Update README.md (link all docs)
  ├─ SendMessage shutdown to all team members
  ├─ Wait for shutdown approvals
  ├─ TeamDelete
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
├── STATUS.md                    # Progress tracking (throughout) + team info
├── CHANGES.md                   # Comprehensive change log (Phase 5)
├── platform-backend/            # Git worktree (not repos/)
├── platform-domain-types/       # Git worktree (not repos/)
└── [other repo worktrees]/      # Git worktrees (not repos/)
```

### Critical Reminders

- ⚠️ **NEVER work in `dx-claude/repos/`** - only in `dx-claude/tasks/<task-name>/`
- ⚠️ **All documentation files** go in task directory root, not in repo worktrees
- ⚠️ **All code changes** happen in repo worktrees within task directory
- ⚠️ **All agents MUST join team** and use task list for coordination
- ⚠️ **Communication via SendMessage** - not implicit coordination

---

## Key Principles

### Team Coordination (CRITICAL)
1. **TeamCreate** at start → **TeamDelete** at end
2. All agents join team with `team_name` parameter
3. Agents claim tasks via `TaskUpdate(owner, status)`
4. Communication via `SendMessage` (no polling)
5. Progress visibility via `TaskList`

### Agent Communication Patterns
- **Agent → Team Lead**: Status updates, completion notices, questions
- **Agent ↔ Agent**: Direct dev ↔ reviewer messaging for iterations
- **Team Lead → Agent**: Shutdown requests, feedback, instructions

### Parallel Work
- Launch ALL parallel agents in **SINGLE message** with MULTIPLE Task calls
- Each agent claims independent task from TaskList
- Agents coordinate via SendMessage if needed

### Limits
- 2 architectural refinement cycles max
- 3 code review iterations max per stream
- 2 integration fix cycles max
- 2 minutes max wait per agent shutdown

---

## Documentation Files

📖 **[PHASES.md](PHASES.md)** - Detailed phase-by-phase implementation instructions

🤖 **[AGENT_TEMPLATES.md](AGENT_TEMPLATES.md)** - Agent spawn prompt templates for all roles

📋 **[REFERENCE.md](REFERENCE.md)** - Quick reference checklists and troubleshooting guide

---

## Getting Started

1. **Read this overview** to understand the workflow
2. **Review [PHASES.md](PHASES.md)** for detailed phase instructions
3. **Use [AGENT_TEMPLATES.md](AGENT_TEMPLATES.md)** when spawning agents
4. **Refer to [REFERENCE.md](REFERENCE.md)** for checklists and troubleshooting

---

## What This Skill Provides

✅ **Visibility** - TaskList shows all work in progress
✅ **Communication** - SendMessage enables direct agent interaction
✅ **Coordination** - Formal task claiming and dependencies
✅ **Autonomy** - Agents can discover and claim available work
✅ **Clean Lifecycle** - Proper team creation and cleanup
✅ **Progress Tracking** - Real-time via task statuses
✅ **Direct Collaboration** - Agents can message each other

---

**Complexity threshold:** Use this for 3+ components/architectural decisions/multi-repo work, otherwise use task-implementation-simple.
