#!/bin/bash

# Quick ACL Sandbox Verification Script
# Checks if ACL sandbox is properly configured
# Exit code 0 = sandbox active, 1 = not active
# Linux only — relies on getfacl

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo "   The ACL sandbox relies on Linux-specific tools (setfacl/getfacl)."
    echo "   A separate macOS-compatible skill will be available in the future."
    exit 1
fi

CLAUDE_USER="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"

# Silent mode - just exit codes
if [ "$1" = "--silent" ] || [ "$1" = "-q" ]; then
    SILENT=true
else
    SILENT=false
fi

# Check if claude-code user exists
if ! id "$CLAUDE_USER" &>/dev/null; then
    [ "$SILENT" = false ] && echo "❌ Sandbox not active: $CLAUDE_USER user does not exist"
    exit 1
fi

# Check if we can find the directory config
CONF_FILE="./claude-permissions.conf"
if [ ! -f "$CONF_FILE" ]; then
    # Try to find it in skill directory
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    CONF_FILE="$SCRIPT_DIR/claude-permissions.conf"
    if [ ! -f "$CONF_FILE" ]; then
        [ "$SILENT" = false ] && echo "⚠️  Cannot verify: claude-permissions.conf not found"
        exit 1
    fi
fi

# Get first non-comment, non-empty directory from config
first_dir=$(grep -v '^#' "$CONF_FILE" | grep -v '^[[:space:]]*$' | head -1)
if [ -z "$first_dir" ]; then
    [ "$SILENT" = false ] && echo "⚠️  Cannot verify: No directories in ACL config"
    exit 1
fi

# Expand tilde to home directory
expanded_dir="${first_dir/#\~/$HOME}"

# Check if directory exists
if [ ! -d "$expanded_dir" ]; then
    [ "$SILENT" = false ] && echo "⚠️  Directory does not exist: $first_dir"
    exit 1
fi

# Check if ACL is present
if ! getfacl "$expanded_dir" 2>/dev/null | grep -q "user:$CLAUDE_USER:"; then
    [ "$SILENT" = false ] && echo "❌ Sandbox not active: No ACL found on $first_dir"
    exit 1
fi

# Success
if [ "$SILENT" = false ]; then
    echo "✅ Sandbox active: ACLs configured for $CLAUDE_USER"
fi
exit 0
