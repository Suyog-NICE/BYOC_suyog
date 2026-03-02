#!/bin/bash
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

# Step 2: Check for wrapper script
echo "Step 2: Credential proxy script"
echo "-------------------------------"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
WRAPPER_SCRIPT="$REPO_ROOT/scripts/get-aws-credentials.sh"

if [ -f "$WRAPPER_SCRIPT" ]; then
    echo "  Script exists: $WRAPPER_SCRIPT"
    echo "  This is part of the repository, so it will not be deleted."
    echo ""
    echo "  Note: The script has baked-in configuration values."
    echo "  If you re-run setup-aws-credential-proxy.sh, it will"
    echo "  detect this and offer to reconfigure."
else
    echo "  ✓ Script not found (already removed or never installed)"
fi

echo ""
echo "=================================================="
echo "✅ AWS Credential Proxy Removed!"
echo "=================================================="
echo ""
echo "Note: You may need to update .claude/settings.local.json"
echo "to revert awsCredentialExport to the direct aws-vault command:"
echo ""
echo "  \"awsCredentialExport\": \"aws-vault exec be-eu1 --json | jq '{Credentials:{AccessKeyId:.AccessKeyId, SecretAccessKey:.SecretAccessKey, SessionToken:.SessionToken}}'\""
echo ""
