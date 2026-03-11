#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Parse arguments
SESSION_NAME="dx-claude"
DANGEROUS_FLAG=""

# Check for --dangerously-skip-permissions flag (command line or environment variable)
if [[ "$*" == *"--dangerously-skip-permissions"* ]] || [[ "$CLAUDE_DANGEROUSLY_SKIP_PERMISSIONS" == "true" ]]; then
    DANGEROUS_FLAG="--dangerously-skip-permissions"
fi

# Extract session name (first non-flag argument)
for arg in "$@"; do
    if [[ "$arg" != --* ]]; then
        SESSION_NAME="$arg"
        break
    fi
done

# Detect claude binary location (use full path for sudo)
# Prefer /usr/local/bin/claude (system symlink) to match sudoers entry
if [ -x "/usr/local/bin/claude" ]; then
    CLAUDE_BIN="/usr/local/bin/claude"
else
    CLAUDE_BIN=$(which claude 2>/dev/null || echo "claude")
fi

# Build base claude command
CLAUDE_BASE="$CLAUDE_BIN${DANGEROUS_FLAG:+ $DANGEROUS_FLAG}"

# Run as claude-code user if not already running as that user
# This respects the ACL sandbox setup (see skills/setup-acl-sandbox)
if [[ "$(whoami)" == "claude-code" ]]; then
    CLAUDE_CMD="$CLAUDE_BASE"
elif id -u claude-code &>/dev/null; then
    # claude-code user exists, use it with full path (PATH not inherited)
    CLAUDE_CMD="sudo -u claude-code $CLAUDE_BASE"
else
    # claude-code user doesn't exist, warn and run as current user
    echo "Warning: claude-code user not found. Running as current user."
    echo "For ACL sandbox setup, see: skills/setup-acl-sandbox (Linux) or skills/setup-acl-sandbox-macos (macOS)"
    echo ""
    CLAUDE_CMD="$CLAUDE_BASE"
fi

# Re-apply file ACL to ~/.claude.json (Claude overwrites it on every run, stripping ACLs) - macOS only
if [[ "$(uname -s)" == "Darwin" ]] && [[ "$CLAUDE_CMD" == *"sudo -u claude-code"* ]] && [ -f "$HOME/.claude.json" ]; then
    FILE_ACE="claude-code allow read,write,execute,delete,append,readattr,writeattr,readextattr,writeextattr"
    chmod +a "$FILE_ACE" "$HOME/.claude.json" 2>/dev/null || true
fi

# Check if session already exists
if tmux has-session -t "$SESSION_NAME" 2>/dev/null; then
    echo "Error: tmux session '$SESSION_NAME' already exists."
    echo ""
    echo "To attach to the existing session:"
    echo "  tmux attach -t $SESSION_NAME"
    echo ""
    echo "To start a new session with a different name:"
    echo "  ./start-claude.sh my-session"
    echo "  ./start-claude.sh my-session --dangerously-skip-permissions"
    echo ""
    echo "To kill the existing session and start fresh:"
    echo "  tmux kill-session -t $SESSION_NAME && ./start-claude.sh"
    exit 1
fi

# Check if .tmux.conf exists and use it
if [ -f "$SCRIPT_DIR/.tmux.conf" ]; then
    tmux -f "$SCRIPT_DIR/.tmux.conf" new-session -s "$SESSION_NAME" -n "Claude" -c "$SCRIPT_DIR" "$CLAUDE_CMD"
else
    tmux new-session -s "$SESSION_NAME" -n "Claude" -c "$SCRIPT_DIR" "$CLAUDE_CMD"
fi
