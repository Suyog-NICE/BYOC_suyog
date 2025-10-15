#!/bin/bash
tmux new-session -s dx-claude -n "Claude Supervisor" -c . 'claude "Read SUPERVISOR.md and recover session"'
