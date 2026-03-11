#!/usr/bin/env bash
set -e

# Claude Code Passwordless Sudo Removal Script
# Removes sudoers configuration for passwordless claude access
# Linux only — part of the ACL sandbox skill

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo "   The ACL sandbox relies on Linux-specific tools (setfacl/getfacl)."
    echo "   A separate macOS-compatible skill will be available in the future."
    exit 1
fi

MAIN_USER="${SUDO_USER:-$USER}"
SUDOERS_FILE="/etc/sudoers.d/claude-code"

echo "=================================================="
echo "Claude Code Passwordless Sudo Removal"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo ./remove-passwordless-sudo.sh"
    exit 1
fi

# Check if sudoers file exists
if [ ! -f "$SUDOERS_FILE" ]; then
    echo "✓ Sudoers file does not exist: $SUDOERS_FILE"
    echo "  Nothing to remove."
    echo ""
else
    echo "Current sudoers configuration:"
    echo ""
    cat "$SUDOERS_FILE"
    echo ""
    read -p "Remove this sudoers file? (y/N) " -n 1 -r
    echo

    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -f "$SUDOERS_FILE"
        echo ""
        echo "✓ Removed: $SUDOERS_FILE"
        echo ""
    else
        echo ""
        echo "Keeping sudoers file. Exiting."
        exit 0
    fi
fi

# Check for alias in shell config files
echo "Checking for claude alias in shell configuration..."
echo ""

ALIAS_FOUND=false
for rc_file in "/home/$MAIN_USER/.bashrc" "/home/$MAIN_USER/.zshrc"; do
    if [ -f "$rc_file" ]; then
        if grep -q "alias claude='sudo -u claude-code" "$rc_file" 2>/dev/null; then
            echo "⚠️  Found alias in $rc_file:"
            grep "alias claude=" "$rc_file" 2>/dev/null || true
            echo ""
            ALIAS_FOUND=true
        fi
    fi
done

if [ "$ALIAS_FOUND" = true ]; then
    echo "To remove the alias, manually edit your shell config file(s) and remove the line:"
    echo "  alias claude='sudo -u claude-code /path/to/claude'"
    echo ""
    echo "Then reload your shell:"
    echo "  source ~/.bashrc  # or source ~/.zshrc"
    echo ""
else
    echo "✓ No claude alias found in shell configuration"
    echo ""
fi

echo "=================================================="
echo "✅ Passwordless Sudo Removed!"
echo "=================================================="
echo ""
echo "To run claude as claude-code user now, you'll need to enter password:"
echo "  sudo -u claude-code claude"
echo ""
