#!/usr/bin/env bash

# Script to capture history from all tmux windows and panes
# Used by Supervisor Claude to get status of all child Claude instances

echo "=========================================="
echo "TMUX SESSION HISTORY CAPTURE"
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
echo

# List all windows in the current session
tmux list-windows -F "#{window_index}|#{window_name}|#{window_layout}" | while IFS='|' read -r window_index window_name window_layout; do
    echo "==========================================  "
    echo "WINDOW $window_index: $window_name"
    echo "=========================================="
    echo "Layout: $window_layout"

    # Get window dimensions and pane count
    window_info=$(tmux list-windows -t "$window_index" -F "#{window_width}x#{window_height} (#{window_panes} panes)")
    echo "Dimensions: $window_info"
    echo

    # List all panes in this window with detailed layout info
    tmux list-panes -t "$window_index" -F "#{pane_index}|#{pane_id}|#{pane_active}|#{pane_current_command}|#{pane_width}|#{pane_height}|#{pane_left}|#{pane_top}" | while IFS='|' read -r pane_index pane_id pane_active pane_command pane_width pane_height pane_left pane_top; do
        echo "------------------------------------------"
        echo "PANE $pane_index (ID: $pane_id)"
        echo "Active: $pane_active | Command: $pane_command"
        echo "Size: ${pane_width}x${pane_height} | Position: ${pane_left},${pane_top}"
        echo "------------------------------------------"

        # Capture the last 100 lines from this pane
        echo "Last 100 lines of history:"
        echo
        tmux capture-pane -t "$pane_id" -p -S -100 2>/dev/null || {
            echo "[No history available or pane not accessible]"
        }
        echo
        echo "--- End of Pane $pane_index ---"
        echo
    done

    echo
done

echo "=========================================="
echo "CAPTURE COMPLETE"
echo "=========================================="