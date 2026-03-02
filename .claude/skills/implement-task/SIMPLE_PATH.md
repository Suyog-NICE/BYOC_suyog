# Simple Path

**Pattern:** Team Setup → Developer ↔ Code-Reviewer (peer-to-peer, max 3 iterations) → Team Shutdown

Use for straightforward implementation that benefits from code review but doesn't need architecture.

> **Agent Prompt Templates**: See `skills/implement-task/AGENT_PROMPTS.md` for full spawn prompts.

---

## Phase 0: Team Setup

**Create implementation team:**

```
TeamCreate(
  team_name: "implement-<task-name>",
  description: "Simple implementation: [brief task description]",
  agent_type: "team-lead"
)
```

This creates:
- Team directory at `~/.claude/teams/implement-<task-name>/`
- Task list at `~/.claude/tasks/implement-<task-name>/`
- Team coordination structure

---

## Phase 1: Developer-Reviewer Cycle

### Step 1: Spawn Developer & Reviewer as Teammates

**CRITICAL**: Spawn both in SINGLE message with MULTIPLE Task calls from **dx-claude root directory**.

Use the **Simple Path Developer** and **Simple Path Reviewer** templates from `skills/implement-task/AGENT_PROMPTS.md`.

Fill in placeholders:
- `[task description]` — what to implement
- `[task-name]` — task directory name
- `[repo]` — repository name

```
Task(subagent_type: "developer",
  team_name: "implement-<task-name>",
  name: "developer",
  prompt: "[Simple Path Developer template from AGENT_PROMPTS.md]")

Task(subagent_type: "code-reviewer",
  team_name: "implement-<task-name>",
  name: "code-reviewer",
  prompt: "[Simple Path Reviewer template from AGENT_PROMPTS.md]")
```

### Step 2: Monitor Team Progress

**You are the team lead.** Messages from teammates are **automatically delivered** to you.

**DO:**
- Wait for teammates to work autonomously
- Be patient with idle notifications (idle = waiting for input, not done)
- Only intervene when asked or for escalations

**DON'T:**
- Manually check status (messages auto-delivered)
- Comment on idle state (it's normal)
- Relay messages between developer and reviewer (they communicate directly)

### Step 3: Handle Escalations

If teammates escalate issues to you:
- Review the situation
- Make decisions on behalf of user or use AskUserQuestion if unclear
- Send guidance back using SendMessage

---

## Phase 2: Termination & Team Shutdown

When developer and reviewer report completion (approval or 3 iterations):

### Step 4a: Update Documentation

1. Update STATUS.md with final state and outcomes
2. Verify changes were properly committed

### Step 4b: Gracefully Shut Down Team

**CRITICAL**: Shut down teammates before deleting team:

```
SendMessage(
  type: "shutdown_request",
  recipient: "developer",
  content: "Task complete, gracefully shutting down. Thank you!")

SendMessage(
  type: "shutdown_request",
  recipient: "code-reviewer",
  content: "Review cycle complete, gracefully shutting down. Thank you!")
```

Wait for shutdown responses (teammates will approve and exit).

### Step 4c: Delete Team

After all teammates have shut down:

```
TeamDelete()
```

This removes:
- Team directory (`~/.claude/teams/implement-<task-name>/`)
- Task list directory (`~/.claude/tasks/implement-<task-name>/`)

### Step 4d: Present Summary to User

Present summary:
- Number of iterations completed
- Key changes made in each iteration
- Final Code-Reviewer verdict
- Files modified
- Test results

Use AskUserQuestion to ask user for next steps.
