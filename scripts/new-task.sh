#!/usr/bin/env bash

# new-task.sh - Create a new task workspace with git worktrees
# Usage: ./new-task.sh <task-name> <readme-content>

set -e

# Check arguments
if [ $# -ne 2 ]; then
    echo "Usage: $0 <task-name> <readme-content>"
    echo "Example: $0 DE-12345 'Work on JIRA DE-12345'"
    exit 1
fi

TASK_NAME="$1"
README_CONTENT="$2"

# Validate task name (no spaces, reasonable characters)
if [[ ! "$TASK_NAME" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    echo "Error: Task name can only contain letters, numbers, hyphens, and underscores"
    exit 1
fi

# Get the claude root directory (one level up from scripts)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TASK_DIR="$CLAUDE_ROOT/tasks/$TASK_NAME"
REPOS_DIR="$CLAUDE_ROOT/repos"

echo "Creating new task: $TASK_NAME"
echo "Task directory: $TASK_DIR"

# Check if task directory already exists
if [ -d "$TASK_DIR" ]; then
    echo "Error: Task directory '$TASK_DIR' already exists!"
    echo "Use a different task name or remove the existing directory."
    exit 1
fi

# Check if repos directory exists
if [ ! -d "$REPOS_DIR" ]; then
    echo "Error: repos directory '$REPOS_DIR' does not exist!"
    echo "Make sure you're running this from the claude root directory."
    exit 1
fi

# Create the task directory
echo "Creating task directory..."
mkdir -p "$TASK_DIR"

# Create symlinks to shared resources
echo "Creating symlinks..."
ln -sf "../../CLAUDE.md" "$TASK_DIR/CLAUDE.md"
ln -sf "../../CLAUDE_TASK_WORKER.md" "$TASK_DIR/CLAUDE_TASK_WORKER.md"
ln -sf "../../.claude" "$TASK_DIR/.claude"
ln -sf "../../.mcp.json" "$TASK_DIR/.mcp.json"
ln -sf "../../protocols" "$TASK_DIR/protocols"
if [ -d "$CLAUDE_ROOT/scripts" ]; then
    ln -sf "../../scripts" "$TASK_DIR/scripts"
fi

# Create README.md with task info
echo "Creating README.md..."
cat > "$TASK_DIR/README.md" << EOF
# Task: $TASK_NAME

Created: $(date '+%Y-%m-%d %H:%M:%S')

## Description

$README_CONTENT
EOF

# Create STATUS.md with simple template
echo "Creating STATUS.md..."
cat > "$TASK_DIR/STATUS.md" << EOF
# Status: $TASK_NAME

Created: $(date '+%Y-%m-%d %H:%M:%S')

This file will be updated by the subagent as notable progress is made on the task.
EOF

# Find all git repositories in repos/ directory
echo "Scanning for git repositories..."
REPO_COUNT=0
for repo_path in "$REPOS_DIR"/*; do
    if [ -d "$repo_path" ] && [ -d "$repo_path/.git" ]; then
        repo_name=$(basename "$repo_path")
        echo "Found repository: $repo_name"


        REPO_COUNT=$((REPO_COUNT + 1))
    fi
done

if [ $REPO_COUNT -eq 0 ]; then
    echo "Warning: No git repositories found in $REPOS_DIR"
    echo "Make sure you have cloned some repositories first."
else
    echo "Found $REPO_COUNT git repositories"
fi


# Create git worktrees for each repository
echo "Creating git worktrees..."
for repo_path in "$REPOS_DIR"/*; do
    if [ -d "$repo_path" ] && [ -d "$repo_path/.git" ]; then
        repo_name=$(basename "$repo_path")
        worktree_path="$TASK_DIR/$repo_name"

        echo "Creating worktree for $repo_name..."

        # Get the default branch for this repo
        cd "$repo_path"
        default_branch=$(git symbolic-ref refs/remotes/origin/HEAD | sed 's@^refs/remotes/origin/@@')

        # Create the worktree
        #if git worktree add "$worktree_path" "$default_branch" 2>/dev/null; then
        if git worktree add "$worktree_path" --detach "$default_branch"; then
            echo "  ✓ Created worktree: $worktree_path"
        else
            echo "  ⚠ Failed to create worktree for $repo_name"
            echo "    This might be normal if the repo has issues or is empty"
        fi
    fi
done

echo ""
echo "Task workspace created successfully!"
echo "Task directory: $TASK_DIR"

# Check if open-task.sh exists and call it
OPEN_TASK_SCRIPT="$SCRIPT_DIR/open-task.sh"
if [ -f "$OPEN_TASK_SCRIPT" ] && [ -x "$OPEN_TASK_SCRIPT" ]; then
    echo "Opening task workspace..."
    "$OPEN_TASK_SCRIPT" "$TASK_NAME"
else
    echo "Note: open-task.sh not found or not executable"
    echo "You can manually navigate to: $TASK_DIR"
fi

echo "Done!"
