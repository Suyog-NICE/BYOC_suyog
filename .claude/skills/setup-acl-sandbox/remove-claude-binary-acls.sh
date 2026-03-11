#!/usr/bin/env bash
set -e

# Claude Binary ACL Removal Script
# Removes ACLs for claude-code user from Claude Code binary paths
# Linux only — relies on setfacl, getfacl

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo "   The ACL sandbox relies on Linux-specific tools (setfacl/getfacl)."
    echo "   A separate macOS-compatible skill will be available in the future."
    exit 1
fi

CLAUDE_USER="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"

echo "=================================================="
echo "Claude Binary ACL Removal"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo ./remove-claude-binary-acls.sh"
    exit 1
fi

# Check if claude-code user exists
if ! id "$CLAUDE_USER" &>/dev/null; then
    echo "⚠️  User $CLAUDE_USER does not exist"
    echo "   No ACLs to remove"
    exit 0
fi

# Try to detect claude installation
CLAUDE_PATH=$(su - "$MAIN_USER" -c "which claude 2>/dev/null" || echo "")

if [ -z "$CLAUDE_PATH" ]; then
    echo "⚠️  Claude binary not found"
    echo ""
    echo "Could not auto-detect Claude installation."
    echo ""
    echo "If you have Claude installed, you can manually remove ACLs:"
    echo "  sudo setfacl -x u:$CLAUDE_USER /home/$MAIN_USER"
    echo "  sudo setfacl -x u:$CLAUDE_USER /home/$MAIN_USER/.local"
    echo "  sudo setfacl -R -x u:$CLAUDE_USER /home/$MAIN_USER/.local/share/claude"
    echo ""
    exit 0
fi

echo "Found Claude at: $CLAUDE_PATH"
echo ""

# Resolve to real path
REAL_CLAUDE_PATH=$(readlink -f "$CLAUDE_PATH")
CLAUDE_VERSIONS_DIR=$(dirname "$REAL_CLAUDE_PATH")
CLAUDE_SHARE_DIR=$(dirname "$CLAUDE_VERSIONS_DIR")
CLAUDE_BIN_DIR=$(dirname "$CLAUDE_PATH")
CLAUDE_LOCAL_DIR=$(dirname "$CLAUDE_BIN_DIR")
HOME_DIR=$(eval echo ~"$MAIN_USER")

echo "Directory structure:"
echo "  Home:              $HOME_DIR"
echo "  ~/.local:          $CLAUDE_LOCAL_DIR"
echo "  ~/.local/bin:      $CLAUDE_BIN_DIR"
echo "  ~/.local/share:    $(dirname "$CLAUDE_SHARE_DIR")"
echo "  claude directory:  $CLAUDE_SHARE_DIR"
echo "  versions directory: $CLAUDE_VERSIONS_DIR"
echo ""

# Step 1: Remove ACLs from parent directories
echo "Step 1: Removing ACLs from parent directories"
echo "--------------------------------------------"

# List of directories where we added ACLs
claude_acl_dirs=(
    "$HOME_DIR"
    "$CLAUDE_LOCAL_DIR"
    "$CLAUDE_BIN_DIR"
    "$(dirname "$CLAUDE_SHARE_DIR")"
    "$CLAUDE_SHARE_DIR"
    "$CLAUDE_VERSIONS_DIR"
)

for dir in "${claude_acl_dirs[@]}"; do
    if [ -d "$dir" ]; then
        echo "  Processing: $dir"

        # Remove ACL for claude-code user (non-recursive)
        if setfacl -x u:$CLAUDE_USER "$dir" 2>/dev/null; then
            echo "    ✓ ACL removed"
        else
            echo "    ⚠️  No ACL found or already removed"
        fi

        # Remove default ACL
        setfacl -d -x u:$CLAUDE_USER "$dir" 2>/dev/null || true
    fi
done

echo ""

# Step 2: Remove recursive ACLs from claude installation directories
echo "Step 2: Removing recursive ACLs from Claude directories"
echo "-------------------------------------------------------"

if [ -d "$CLAUDE_SHARE_DIR" ]; then
    echo "  Processing: $CLAUDE_SHARE_DIR"

    # Remove regular ACLs recursively
    echo "    - Removing recursive ACLs..."
    if setfacl -R -x u:$CLAUDE_USER "$CLAUDE_SHARE_DIR" 2>/dev/null; then
        echo "      ✓ Recursive ACLs removed"
    else
        echo "      ⚠️  No ACLs found or already removed"
    fi

    # Remove default ACLs recursively
    echo "    - Removing default ACLs..."
    setfacl -R -d -x u:$CLAUDE_USER "$CLAUDE_SHARE_DIR" 2>/dev/null || true
    echo "      ✓ Default ACLs removed"
fi

echo ""

# Step 3: Remove ACL from symlink
echo "Step 3: Removing ACL from claude symlink"
echo "----------------------------------------"

if [ -L "$CLAUDE_PATH" ] || [ -f "$CLAUDE_PATH" ]; then
    echo "  Processing: $CLAUDE_PATH"

    if setfacl -x u:$CLAUDE_USER "$CLAUDE_PATH" 2>/dev/null; then
        echo "    ✓ ACL removed"
    else
        echo "    ⚠️  No ACL found or already removed"
    fi
fi

echo ""

# Step 4: Remove system-wide symlink
echo "Step 4: Removing system-wide symlink"
echo "------------------------------------"

SYSTEM_LINK="/usr/local/bin/claude"

if [ -L "$SYSTEM_LINK" ]; then
    link_target=$(readlink "$SYSTEM_LINK")
    echo "  Found symlink: $SYSTEM_LINK -> $link_target"

    # Only remove if it points to the main user's claude installation
    if [ "$link_target" = "$CLAUDE_PATH" ]; then
        rm -f "$SYSTEM_LINK"
        echo "  ✓ Symlink removed"
    else
        echo "  ⚠️  Symlink points elsewhere, leaving it alone"
    fi
else
    echo "  ✓ No symlink found at $SYSTEM_LINK"
fi

echo ""
echo "=================================================="
echo "✅ Claude Binary ACLs Removed!"
echo "=================================================="
echo ""
echo "All ACLs for $CLAUDE_USER have been removed from:"
echo "  - Home directory and parent paths"
echo "  - Claude installation directory"
echo "  - Claude binary symlink"
echo "  - System-wide symlink (/usr/local/bin/claude)"
echo ""
