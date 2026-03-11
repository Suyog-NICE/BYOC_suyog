#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

SESSION_NAME="${1:-dx-claude-supervisor}"

# Check if session already exists
if tmux has-session -t "$SESSION_NAME" 2>/dev/null; then
    echo "Error: tmux session '$SESSION_NAME' already exists."
    echo ""
    echo "To attach to the existing session:"
    echo "  tmux attach -t $SESSION_NAME"
    echo ""
    echo "To start a new session with a different name:"
    echo "  ./start-supervisor.sh my-session"
    echo ""
    echo "To kill the existing session and start fresh:"
    echo "  tmux kill-session -t $SESSION_NAME && ./start-supervisor.sh"
    exit 1
fi

# Check if .tmux.conf exists and use it
if [ -f "$SCRIPT_DIR/.tmux.conf" ]; then
    tmux -f "$SCRIPT_DIR/.tmux.conf" new-session -s "$SESSION_NAME" -n "Claude Supervisor" -c "$SCRIPT_DIR" 'claude "Read SUPERVISOR.md"'
else
    tmux new-session -s "$SESSION_NAME" -n "Claude Supervisor" -c "$SCRIPT_DIR" 'claude "Read SUPERVISOR.md"'
fi
