#!/usr/bin/env bash

# Script to capture history from a specific tmux pane
# Usage: ./capture-tmux-subagent-pane.sh <window_index> <pane_index> [number_of_lines]
# Used by Supervisor Claude to get status of specific child Claude instances

# Check for required arguments
if [ $# -lt 2 ]; then
    echo "Usage: $0 <window_index> <pane_index> [number_of_lines]"
    echo "  window_index: tmux window index (e.g., 0, 1, 2...)"
    echo "  pane_index: tmux pane index within the window (e.g., 0, 1, 2...)"
    echo "  number_of_lines: optional, number of lines to capture (default: full history)"
    exit 1
fi

WINDOW_INDEX="$1"
PANE_INDEX="$2"
NUMBER_OF_LINES="${3:-}"  # Optional third argument

echo "=========================================="
echo "TMUX PANE HISTORY CAPTURE"
echo "Timestamp: $(date)"
echo "=========================================="
echo

# Check if we're in a tmux session
if [ -z "$TMUX" ]; then
    echo "ERROR: Not running inside a tmux session"
    exit 1
fi

# Get the current session name
SESSION_NAME=$(tmux display-message -p '#S')
echo "Session: $SESSION_NAME"
echo "Target: Window $WINDOW_INDEX, Pane $PANE_INDEX"
if [ -n "$NUMBER_OF_LINES" ]; then
    echo "Lines to capture: $NUMBER_OF_LINES"
else
    echo "Lines to capture: Full history"
fi
echo

# Verify the window exists
if ! tmux list-windows -F "#{window_index}" | grep -q "^${WINDOW_INDEX}$"; then
    echo "ERROR: Window $WINDOW_INDEX does not exist"
    exit 1
fi

# Get window info
window_info=$(tmux list-windows -t "$WINDOW_INDEX" -F "#{window_name}|#{window_layout}|#{window_width}x#{window_height}|#{window_panes}")
IFS='|' read -r window_name window_layout window_dimensions window_panes <<< "$window_info"

echo "Window $WINDOW_INDEX: $window_name"
echo "Layout: $window_layout"
echo "Dimensions: $window_dimensions ($window_panes panes)"
echo

# Verify the pane exists in this window
if ! tmux list-panes -t "$WINDOW_INDEX" -F "#{pane_index}" | grep -q "^${PANE_INDEX}$"; then
    echo "ERROR: Pane $PANE_INDEX does not exist in window $WINDOW_INDEX"
    exit 1
fi

# Get pane info
pane_info=$(tmux list-panes -t "$WINDOW_INDEX.$PANE_INDEX" -F "#{pane_id}|#{pane_active}|#{pane_current_command}|#{pane_width}|#{pane_height}|#{pane_left}|#{pane_top}")
IFS='|' read -r pane_id pane_active pane_command pane_width pane_height pane_left pane_top <<< "$pane_info"

echo "------------------------------------------"
echo "PANE $PANE_INDEX (ID: $pane_id)"
echo "Active: $pane_active | Command: $pane_command"
echo "Size: ${pane_width}x${pane_height} | Position: ${pane_left},${pane_top}"
echo "------------------------------------------"
echo

# Capture pane history
if [ -n "$NUMBER_OF_LINES" ]; then
    echo "Last $NUMBER_OF_LINES lines of history:"
    tmux capture-pane -t "$pane_id" -p -S "-${NUMBER_OF_LINES}" 2>/dev/null || {
        echo "[No history available or pane not accessible]"
        exit 1
    }
else
    echo "Full pane history:"
    tmux capture-pane -t "$pane_id" -p -S - 2>/dev/null || {
        echo "[No history available or pane not accessible]"
        exit 1
    }
fi

echo
echo "=========================================="
echo "CAPTURE COMPLETE"
echo "=========================================="

