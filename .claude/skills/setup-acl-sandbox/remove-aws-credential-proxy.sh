#!/usr/bin/env bash
set -e

# AWS Credential Proxy Removal Script
# Removes the sudoers entry and resets the wrapper script placeholders
# Linux only — part of the ACL sandbox skill

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo "   The ACL sandbox relies on Linux-specific tools (setfacl/getfacl)."
    echo "   A separate macOS-compatible skill will be available in the future."
    exit 1
fi

MAIN_USER="${SUDO_USER:-$USER}"
SUDOERS_FILE="/etc/sudoers.d/claude-code-aws-credentials"

echo "=================================================="
echo "AWS Credential Proxy Removal"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo ./remove-aws-credential-proxy.sh"
    exit 1
fi

# Step 1: Remove sudoers entry
echo "Step 1: Removing sudoers entry"
echo "------------------------------"

if [ -f "$SUDOERS_FILE" ]; then
    echo "  Current configuration:"
    echo ""
    cat "$SUDOERS_FILE"
    echo ""
    read -p "Remove this sudoers file? (y/N) " -n 1 -r
    echo

    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -f "$SUDOERS_FILE"
        echo "  ✓ Removed $SUDOERS_FILE"
    else
        echo "  Keeping sudoers file."
    fi
else
    echo "  ✓ Sudoers file does not exist: $SUDOERS_FILE"
fi

echo ""

# Step 2: Remove AWS env vars from claude-code's .bashrc
echo "Step 2: Removing AWS env vars from claude-code .bashrc"
echo "--------------------------------------------------------"

CLAUDE_HOME="$(getent passwd claude-code | cut -d: -f6 2>/dev/null || echo "/home/claude-code")"
CLAUDE_BASHRC="$CLAUDE_HOME/.bashrc"

if [ -f "$CLAUDE_BASHRC" ]; then
    for var in AWS_VAULT_BACKEND AWS_VAULT_PROMPT; do
        if grep -q "^export ${var}=" "$CLAUDE_BASHRC" 2>/dev/null; then
            sed -i "/^export ${var}=/d" "$CLAUDE_BASHRC"
            echo "  ✓ Removed $var from $CLAUDE_BASHRC"
        else
            echo "  ✓ $var not present in $CLAUDE_BASHRC"
        fi
    done
else
    echo "  ✓ $CLAUDE_BASHRC does not exist, nothing to clean"
fi

echo ""

# Step 3: Check for wrapper script
echo "Step 3: Credential proxy script"
echo "-------------------------------"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
WRAPPER_SCRIPT="$REPO_ROOT/scripts/get-aws-credentials.sh"

if [ -f "$WRAPPER_SCRIPT" ]; then
    echo "  Script exists: $WRAPPER_SCRIPT"
    echo "  This is part of the repository and will not be deleted."
else
    echo "  ✓ Script not found (already removed or never installed)"
fi

echo ""
echo "=================================================="
echo "✅ AWS Credential Proxy Removed!"
echo "=================================================="
echo ""
echo "The claude-code user can no longer obtain AWS credentials via the proxy."
echo "If you re-add the ACL sandbox later, re-run setup-aws-credential-proxy.sh."
echo ""
