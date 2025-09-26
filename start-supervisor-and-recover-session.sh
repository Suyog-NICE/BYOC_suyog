#!/bin/bash
tmux new-session -s dx-claude -n "Claude Supervisor" -c . 'echo "Read SUPERVISOR.md and recover session" | claude'
