#!/bin/bash

SESSION_NAME="${1:-dx-claude-supervisor}"

# Check if session already exists
if tmux has-session -t "$SESSION_NAME" 2>/dev/null; then
    echo "Error: tmux session '$SESSION_NAME' already exists."
    echo ""
    echo "To attach to the existing session:"
    echo "  tmux attach -t $SESSION_NAME"
    echo ""
    echo "To kill the existing session and start fresh:"
    echo "  tmux kill-session -t $SESSION_NAME"
    echo "  ./start-supervisor.sh $SESSION_NAME"
    exit 1
fi

# Check if .tmux.conf exists and use it
if [ -f ".tmux.conf" ]; then
    tmux -f .tmux.conf new-session -s "$SESSION_NAME" -n "Claude Supervisor" -c . 'claude "Read SUPERVISOR.md"'
else
    tmux new-session -s "$SESSION_NAME" -n "Claude Supervisor" -c . 'claude "Read SUPERVISOR.md"'
fi
