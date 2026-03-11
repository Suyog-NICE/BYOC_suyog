#!/usr/bin/env bash

# Unified ACL Sandbox Verification Script
# Works on both Linux (getfacl) and macOS (/bin/ls -le)
# Checks if ACL sandbox is properly configured
# Exit code 0 = sandbox active, 1 = not active

CLAUDE_USER="claude-code"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="$(cd "$SCRIPT_DIR/../.claude/skills" && pwd)"

# Silent mode - just exit codes
if [ "$1" = "--silent" ] || [ "$1" = "-q" ]; then
    SILENT=true
else
    SILENT=false
fi

# Check if claude-code user exists
if ! id "$CLAUDE_USER" &>/dev/null; then
    [ "$SILENT" = false ] && echo "Sandbox not active: $CLAUDE_USER user does not exist"
    exit 1
fi

# Find the right conf file based on platform
OS="$(uname -s)"
case "$OS" in
    Darwin)
        CONF_FILE="$SKILLS_DIR/setup-acl-sandbox-macos/claude-permissions.conf"
        ;;
    Linux)
        CONF_FILE="$SKILLS_DIR/setup-acl-sandbox/claude-permissions.conf"
        ;;
    *)
        [ "$SILENT" = false ] && echo "Unsupported platform: $OS"
        exit 1
        ;;
esac

if [ ! -f "$CONF_FILE" ]; then
    [ "$SILENT" = false ] && echo "Cannot verify: claude-permissions.conf not found at $CONF_FILE"
    exit 1
fi

# Get first non-comment, non-empty directory from config
first_dir=$(grep -v '^#' "$CONF_FILE" | grep -v '^[[:space:]]*$' | head -1 | xargs)
if [ -z "$first_dir" ]; then
    [ "$SILENT" = false ] && echo "Cannot verify: No directories in ACL config"
    exit 1
fi

# Check if directory exists
if [ ! -d "$first_dir" ]; then
    [ "$SILENT" = false ] && echo "Directory does not exist: $first_dir"
    exit 1
fi

# Check if ACL is present (platform-specific)
case "$OS" in
    Darwin)
        if ! /bin/ls -le "$first_dir" 2>/dev/null | grep -q "$CLAUDE_USER"; then
            [ "$SILENT" = false ] && echo "Sandbox not active: No ACL found on $first_dir"
            exit 1
        fi
        ;;
    Linux)
        if ! getfacl "$first_dir" 2>/dev/null | grep -q "user:$CLAUDE_USER:"; then
            [ "$SILENT" = false ] && echo "Sandbox not active: No ACL found on $first_dir"
            exit 1
        fi
        ;;
esac

# Success
if [ "$SILENT" = false ]; then
    echo "Sandbox active: ACLs configured for $CLAUDE_USER"
fi
exit 0
