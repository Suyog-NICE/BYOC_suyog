---
name: "Task Context Loader"
description: "Load all markdown files from a task directory to understand task context and status"
when_to_use: "When resuming work on a task, checking task status, or needing to understand what a task is about"
allowed-tools: "Bash, Read, Glob"
---

# Task Context Loader

## Purpose

Quickly load and display all markdown files from a task directory to understand the task's context, current status, and plan.

## When to Use This Skill

Use this skill when:
- **Resuming work** on an existing task
- **Checking task status** for a supervisor or team member
- **Understanding context** before starting work
- **Reviewing multiple tasks** to decide what to work on next

## Core Workflow

### Step 1: Identify the Task Directory

Determine which task to load context from:

```bash
# List all available tasks
ls -1 /home/michal/work/apps/dx-claude/tasks/

# Or if you're already in a task directory
pwd
```

### Step 2: Load All Markdown Files

Find and display all markdown files in one command:

```bash
# Load all markdown files from a specific task
for file in $(find /home/michal/work/apps/dx-claude/tasks/<task-name>/ -maxdepth 1 -name "*.md" -type f | sort); do
  echo "=== $(basename "$file") ==="
  echo ""
  cat "$file"
  echo ""
  echo "---"
  echo ""
done
```

**Notes:**
- `-type f` excludes symlinks (like CLAUDE.md) to avoid duplicates
- `sort` ensures consistent ordering (README.md before STATUS.md)
- For current directory: replace the path with `.`

**For current directory:**
```bash
find . -maxdepth 1 -name "*.md" -type f | sort | while read file; do
  echo "=== $(basename "$file") ==="
  cat "$file"
  echo ""
done
```

### Step 3: Provide Summary

After displaying files, synthesize key information:
- Task objective (from README.md)
- Current status/phase (from STATUS.md)
- Key accomplishments and next steps
- Any blockers mentioned

## Complete Example

**Scenario**: Loading context for task `DE-123-add-api-endpoint`

```bash
# Load all markdown files
for file in $(find /home/michal/work/apps/dx-claude/tasks/DE-123-add-api-endpoint/ -maxdepth 1 -name "*.md" -type f | sort); do
  echo "=== $(basename "$file") ==="
  cat "$file"
  echo ""
  echo "---"
  echo ""
done
```

**Then provide a summary:**
```
## Task Context Summary

**Task**: DE-123 - Add New API Endpoint
**Status**: Phase 2 - Testing in progress
**Completed**: Endpoint created, routing added, unit tests passing
**Next Steps**: Add integration tests, update documentation
**Blockers**: None
```

## Key Tips

- Always verify you're in the right directory before running commands
- Use `head -50` for very large markdown files to preview content
- Combine with git status checks (see CLAUDE_LOCAL_DEVELOPMENT.md) for complete context
- Provide a structured summary after loading files to help understand current state
