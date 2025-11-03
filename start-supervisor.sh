#!/bin/bash

# Check if .tmux.conf exists and use it
if [ -f ".tmux.conf" ]; then
    tmux -f .tmux.conf new-session -s dx-claude -n "Claude Supervisor" -c . 'claude "Read SUPERVISOR.md"'
else
    tmux new-session -s dx-claude -n "Claude Supervisor" -c . 'claude "Read SUPERVISOR.md"'
fi
