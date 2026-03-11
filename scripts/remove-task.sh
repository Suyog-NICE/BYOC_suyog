#!/usr/bin/env bash

# remove-task.sh - Remove a task workspace and clean up git worktrees

set -e

# Function to display usage
usage() {
    echo "Usage: $0 <task-name>"
    echo ""
    echo "Removes a task workspace by:"
    echo "  1. Cleaning up git worktrees"
    echo "  2. Removing the task directory"
    echo ""
    echo "This script handles cases where the directory was already manually deleted."
    exit 1
}

# Check arguments
if [ $# -ne 1 ]; then
    echo "Error: Exactly one argument required"
    usage
fi

TASK_NAME="$1"

# Validate task name (basic validation)
if [[ ! "$TASK_NAME" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    echo "Error: Task name can only contain letters, numbers, hyphens, and underscores"
    exit 1
fi

# Get the claude root directory (one level up from scripts)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TASK_DIR="$CLAUDE_ROOT/tasks/$TASK_NAME"
REPOS_DIR="$CLAUDE_ROOT/repos"

echo "Removing task: $TASK_NAME"
echo "Task directory: $TASK_DIR"

# Check if repos directory exists
if [ ! -d "$REPOS_DIR" ]; then
    echo "Warning: repos directory '$REPOS_DIR' does not exist!"
    echo "Skipping worktree cleanup."
else
    # Clean up git worktrees first
    echo "Cleaning up git worktrees..."

    for repo_path in "$REPOS_DIR"/*; do
        if [ -d "$repo_path" ] && [ -d "$repo_path/.git" ]; then
            repo_name=$(basename "$repo_path")
            worktree_path="$TASK_DIR/$repo_name"

            echo "Checking worktree for $repo_name..."

            # Change to the main repo directory
            cd "$repo_path"

            # Check if this worktree exists in git's records
            # Convert Git Bash path (/c/Users/...) to Windows path (C:/Users/...) for comparison
            worktree_path_normalized=$(echo "$worktree_path" | sed 's|^/\([a-z]\)/|\U\1:/|')
            echo "worktree_path=$worktree_path"
            echo "worktree_path_normalized=$worktree_path_normalized"
            if git worktree list | grep -q "$worktree_path_normalized"; then
                echo "  Removing worktree: $worktree_path"
                # Force remove the worktree (in case the directory is already gone)
                git worktree remove "$worktree_path" --force 2>/dev/null || {
                    echo "  Warning: Failed to remove worktree $worktree_path"
                    echo "  This might be normal if it was already cleaned up"
                }
            else
                echo "  No worktree found for $repo_name (already cleaned up)"
            fi
        fi
    done
fi

# Check if there's a tmux window with this name and offer to kill it
if command -v tmux &> /dev/null && tmux info &> /dev/null; then
    if tmux list-windows -F "#{window_name}" 2>/dev/null | grep -q "^${TASK_NAME}$"; then
        echo ""
        echo "Found tmux window named '$TASK_NAME'"
        read -p "Do you want to close this tmux window? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            tmux kill-window -t "$TASK_NAME"
            echo "  ✓ Closed tmux window: $TASK_NAME"
        else
            echo "  Tmux window '$TASK_NAME' left open"
        fi
    fi
fi

# Remove the task directory if it exists
if [ -d "$TASK_DIR" ]; then
    echo "Removing task directory..."
    rm -rf "$TASK_DIR"
    echo "  ✓ Removed: $TASK_DIR"
else
    echo "Task directory already removed: $TASK_DIR"
fi

echo ""
echo "Task '$TASK_NAME' has been removed successfully!"
