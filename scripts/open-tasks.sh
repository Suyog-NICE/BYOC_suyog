#!/usr/bin/env bash

# Script to open all tasks by calling open-task.sh for each task directory

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TASKS_DIR="$CLAUDE_ROOT/tasks"
OPEN_TASK_SCRIPT="$SCRIPT_DIR/open-task.sh"

echo "Starting to open all tasks..."

# Check if tasks directory exists
if [ ! -d "$TASKS_DIR" ]; then
    echo "Error: tasks/ directory does not exist"
    exit 1
fi

# Check if open-task.sh exists
if [ ! -f "$OPEN_TASK_SCRIPT" ]; then
    echo "Error: open-task.sh script not found at $OPEN_TASK_SCRIPT"
    exit 1
fi

# Find all subdirectories in tasks/
task_dirs=()
while IFS= read -r -d '' dir; do
    task_name=$(basename "$dir")
    task_dirs+=("$task_name")
done < <(find "$TASKS_DIR" -mindepth 1 -maxdepth 1 -type d -print0)

# Check if any task directories were found
if [ ${#task_dirs[@]} -eq 0 ]; then
    echo "No task directories found in $TASKS_DIR/"
    exit 0
fi

echo "Found ${#task_dirs[@]} task(s) to open:"
for task in "${task_dirs[@]}"; do
    echo "  - $task"
done
echo ""

# Process each task directory
success_count=0
failure_count=0

for task in "${task_dirs[@]}"; do
    echo "Opening task: $task"

    # Call open-task.sh with the task name, continue even if it fails
    if "$OPEN_TASK_SCRIPT" "$task" 2>&1; then
        echo "✓ Successfully opened task: $task"
        ((success_count++))
    else
        echo "✗ Failed to open task: $task (continuing with remaining tasks)"
        ((failure_count++))
    fi
    echo ""
done

# Summary
echo "Task opening complete:"
echo "  Successfully opened: $success_count"
echo "  Failed to open: $failure_count"
echo "  Total tasks processed: $((success_count + failure_count))"

# Exit with success if at least one task was processed successfully
# or if no tasks failed (including the case where no tasks exist)
if [ $failure_count -gt 0 ] && [ $success_count -eq 0 ]; then
    exit 1
else
    exit 0
fi