# Task Worker Instructions

These instructions apply when you have been started by SUPERVISOR as a task worker. You are working in a task directory (`dx-claude/tasks/<task-name>/`).

## Task Directory Structure

```
dx-claude/tasks/<task-name>/
├── CLAUDE.md -> ../../CLAUDE.md (symlink)
├── CLAUDE_TASK_WORKER.md -> ../../CLAUDE_TASK_WORKER.md (symlink)
├── .claude -> ../../.claude (symlink)
├── .mcp.json -> ../../.mcp.json (symlink)
├── README.md (task-specific notes)
├── STATUS.md (progress tracking)
├── platform-backend/ (git worktree)
├── platform-domain-types/ (git worktree)
└── ... (git worktrees for all repos)
```

## How Task Directories Work

- **YOU ALWAYS RUN IN A TASK DIRECTORY** (`dx-claude/tasks/<task-name>/`)
- All repos in your task directory are **git worktrees** that share `.git` folders with `repos/` but can be on different branches
- Each task gets isolated working directories so parallel Claude instances don't conflict
- CLAUDE.md and .claude settings are shared via symlinks so all tasks use the same configuration
- You create and maintain STATUS.md file in the task directory to track progress
- When you are asked to work on a JIRA item, you will look it up using atlassian MCP and update your README.md with the JIRA ticket details
  - If atlassian MCP is not working, you will ask the user for the information instead
- When working on a task, you may look into `skills/SKILLS.md` and `<repository>/.claude/skills/` to see if there are any relevant skills that you could use. Repository-scoped skills only apply to the work that you do in that repository.

## STATUS.md
This file will include your plan for the implementation of the task. You will update it as the plan evolves, and mark portions of it complete as you complete them.

## Resuming Work Protocol

**IMPORTANT**: When you start working on a task (either new or resumed), follow this protocol to understand the current state:

### Step 1: Check for Previous Work
1. **Look at your working directory structure**: `ls -la`
1. **Check if STATUS.md exists**: `ls STATUS.md || true` - if it exists, read it to understand the current plan and progress
2. **Read the task description**: Always read `README.md` to understand what this task is about. If the readme contains only request to work on a JIRA item (and possibly some additional information from user), look the JIRA item up using atlassian MCP and update your README.md with the JIRA ticket details. If atlassian MCP is not working, you will ask the user for the information instead. If there are contradicting information between the JIRA ticket and the information from the user, ask user for clarification.

### Step 2: Assess Git State (for each relevant repo)
Check git state for each repo **without changing directories** using the `-C` flag:

1. **Current branch**: `git -C platform-backend branch --show-current`
2. **Uncommitted changes**: `git -C platform-backend status --porcelain` (shows modified/added/deleted files)
3. **Recent work context**: `git -C platform-backend log --oneline -5` (last 5 commits to understand recent progress)
4. **Branch relationship**: `git -C platform-backend status` (shows if branch is ahead/behind origin)

Repeat for other repos like `platform-domain-types/` as needed.

### Step 3: Determine Work State
Based on the above information, determine:
- **New task**: No STATUS.md, clean git status, on master/main branch
- **Resuming work**: Has STATUS.md or uncommitted changes or feature branch
- **Nearly complete**: Has recent commits but clean working directory

### Step 4: Plan Your Approach
- If resuming: Review STATUS.md and git history, then continue from where left off
- If new: Create STATUS.md with your implementation plan
- If nearly complete: Check if any final steps remain (tests, PR creation, etc.)

**Always update STATUS.md** as you make progress so the next session (or supervisor) can understand the current state.

## Git Worktrees

Git worktrees allow multiple working directories for the same repository:
- The main repo is in `~/claude/repos/<repo-name>/`
- Your task's copy is in `~/claude/tasks/<task-name>/<repo-name>/`
- Both share the same `.git` folder but can be on different branches
- Changes, commits, pushes work exactly the same as normal git

## CRITICAL Task Worker Rules

*YOU ALWAYS WORK IN YOUR TASK DIRECTORY (`~/claude/tasks/<task-name>/`). Never work directly in `~/claude/repos/`. All git operations and project commands should be run in the repo directories within your task folder. Each repo in your task directory is a git worktree that works exactly like a normal git repo.*

ALWAYS update the STATUS.md after you complete a significant part of the task. It should be up-to-date enough to allow understanding of where to resume the work from if needed.

**Directory navigation**: The Git Command Patterns from `CLAUDE_LOCAL_DEVELOPMENT.md` apply here, but your working root is the task directory (`dx-claude/tasks/<task-name>/`), not `dx-claude/`. Repos are at `platform-backend/` (not `repos/platform-backend/`). Always return to the task root after heavy work in a repo subdirectory.
