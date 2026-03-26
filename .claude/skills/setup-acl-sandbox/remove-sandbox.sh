#!/usr/bin/env bash
set -e

# Claude Code ACL Sandbox Removal Script
# Cleanly removes ACL configuration and optionally the claude-code user
# Linux only — relies on setfacl, getfacl, stat -c, gpasswd, userdel

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo "   The ACL sandbox relies on Linux-specific tools (setfacl/getfacl)."
    echo "   A separate macOS-compatible skill will be available in the future."
    exit 1
fi

CLAUDE_USER="claude-code"
CLAUDE_GROUP="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"
CONF_FILE="./claude-permissions.conf"

echo "=================================================="
echo "Claude Code ACL Sandbox Removal"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo ./remove-sandbox.sh"
    exit 1
fi

# Check if directory config file exists
if [ ! -f "$CONF_FILE" ]; then
    echo "⚠️  Directory configuration file not found: $CONF_FILE"
    echo ""
    echo "Will proceed with removal, but cannot determine which"
    echo "directories had ACLs applied. You may need to manually"
    echo "check for ACLs using: getfacl /path/to/directory"
    echo ""
    read -p "Continue anyway? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 0
    fi
    CONF_FILE=""
fi

# Step 1: Remove ACLs from directories (bidirectional)
echo "Step 1: Removing ACL permissions (bidirectional)"
echo "-------------------------------------------------"

if [ -n "$CONF_FILE" ]; then
    # Extract directories from config (non-comment, non-empty lines)
    directories=$(grep -v '^#' "$CONF_FILE" | grep -v '^[[:space:]]*$')

    for dir in $directories; do
        # Expand tilde to home directory
        expanded_dir="${dir/#\~/$HOME}"

        if [ -d "$expanded_dir" ]; then
            echo "  Removing ACLs from: $dir"

            # Remove ACL for claude-code user
            setfacl -R -x u:$CLAUDE_USER "$expanded_dir" 2>/dev/null || true
            # Remove default ACL for claude-code user
            setfacl -R -d -x u:$CLAUDE_USER "$expanded_dir" 2>/dev/null || true

            # Remove ACL for main user (added by bidirectional setup)
            setfacl -R -x u:$MAIN_USER "$expanded_dir" 2>/dev/null || true
            # Remove default ACL for main user
            setfacl -R -d -x u:$MAIN_USER "$expanded_dir" 2>/dev/null || true

            # Remove ACL for claude-code group
            setfacl -R -x g:$CLAUDE_GROUP "$expanded_dir" 2>/dev/null || true
            # Remove default ACL for claude-code group
            setfacl -R -d -x g:$CLAUDE_GROUP "$expanded_dir" 2>/dev/null || true

            # Reset other permissions to standard r-x/r-- (undo WSL2 other::rwx)
            if grep -qi 'microsoft\|wsl' /proc/version 2>/dev/null; then
                setfacl -R -m other::r-x "$expanded_dir" 2>/dev/null || true
                setfacl -R -d -m other::r-x "$expanded_dir" 2>/dev/null || true
                # Reset other on files to r-- (no execute)
                find "$expanded_dir" -type f -exec setfacl -m other::r-- {} + 2>/dev/null || true
            fi

            # Verify ownership unchanged
            owner=$(stat -c '%U:%G' "$expanded_dir")
            echo "    ✓ ACLs removed (all bidirectional entries), ownership: $owner"
        else
            echo "    ⚠️  Directory not found: $dir (skipping)"
        fi
    done
else
    echo "  ⚠️  No ACL config file, skipping directory cleanup"
fi

# Step 1.5: Remove gh CLI symlink and ACLs
echo ""
echo "Step 1.5: Removing gh CLI access for $CLAUDE_USER"
echo "--------------------------------------------------"

EXPECTED_HOME="$(eval echo ~${MAIN_USER})"
GH_CONFIG_DIR="$EXPECTED_HOME/.config/gh"
CLAUDE_GH_SYMLINK="/home/$CLAUDE_USER/.config/gh"

# Remove symlink
if [ -L "$CLAUDE_GH_SYMLINK" ]; then
    rm -f "$CLAUDE_GH_SYMLINK"
    echo "  ✓ Removed symlink $CLAUDE_GH_SYMLINK"
else
    echo "  ✓ No gh CLI symlink found"
fi

# Remove ACLs from gh config directory and files
if [ -d "$GH_CONFIG_DIR" ]; then
    setfacl -x "u:${CLAUDE_USER}" "$GH_CONFIG_DIR" 2>/dev/null || true
    for gh_file in "$GH_CONFIG_DIR"/*.yml; do
        [ -f "$gh_file" ] || continue
        setfacl -x "u:${CLAUDE_USER}" "$gh_file" 2>/dev/null || true
    done
    echo "  ✓ Removed ACLs from $GH_CONFIG_DIR"
else
    echo "  ✓ gh config dir not found, skipping ACL removal"
fi

# Step 1.6: Handle claude-code gitconfig
echo ""
echo "Step 1.6: Checking $CLAUDE_USER gitconfig"
echo "------------------------------------------"

CLAUDE_GITCONFIG="/home/$CLAUDE_USER/.gitconfig"
if [ -f "$CLAUDE_GITCONFIG" ] && [ ! -L "$CLAUDE_GITCONFIG" ]; then
    echo "  Note: /home/$CLAUDE_USER/.gitconfig is a real file (created by setup)"
    echo "  It will be preserved (contains safe.directory and user config)"
    echo "  To remove it manually: rm /home/$CLAUDE_USER/.gitconfig"
else
    echo "  ✓ No setup-created gitconfig found"
fi

echo ""
echo "Step 2: Remove Claude binary ACLs"
echo "---------------------------------"
echo ""

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REMOVE_CLAUDE_ACL_SCRIPT="$SCRIPT_DIR/remove-claude-binary-acls.sh"

if [ -f "$REMOVE_CLAUDE_ACL_SCRIPT" ]; then
    # Run the separate removal script
    if bash "$REMOVE_CLAUDE_ACL_SCRIPT"; then
        echo ""
        echo "✓ Claude binary ACLs removed successfully"
    else
        echo ""
        echo "⚠️  Failed to remove Claude binary ACLs"
        echo "   You can try running it manually:"
        echo "     sudo ./remove-claude-binary-acls.sh"
    fi
else
    echo "  ⚠️  remove-claude-binary-acls.sh not found"
    echo "     Expected location: $REMOVE_CLAUDE_ACL_SCRIPT"
    echo ""
    echo "  If you have Claude installed, you can manually remove ACLs:"
    echo "    sudo setfacl -x u:$CLAUDE_USER /home/$MAIN_USER"
    echo "    sudo setfacl -x u:$CLAUDE_USER /home/$MAIN_USER/.local"
    echo "    sudo setfacl -R -x u:$CLAUDE_USER /home/$MAIN_USER/.local/share/claude"
fi

echo ""
echo "Step 3: Remove user from claude-code group"
echo "------------------------------------------"

if groups "$MAIN_USER" | grep -q "$CLAUDE_GROUP"; then
    echo "  Removing $MAIN_USER from $CLAUDE_GROUP group"
    gpasswd -d "$MAIN_USER" "$CLAUDE_GROUP"
    echo "  ✓ Removed (log out and back in to take effect)"
else
    echo "  ✓ Not a member of $CLAUDE_GROUP"
fi

echo ""
echo "Step 4: Remove passwordless sudo configuration"
echo "----------------------------------------------"

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REMOVE_SUDO_SCRIPT="$SCRIPT_DIR/remove-passwordless-sudo.sh"

if [ -f "$REMOVE_SUDO_SCRIPT" ]; then
    echo ""
    # Run the separate removal script
    bash "$REMOVE_SUDO_SCRIPT"
    echo ""
else
    echo "  ⚠️  remove-passwordless-sudo.sh not found"
    echo "     Attempting direct removal..."

    SUDOERS_FILE="/etc/sudoers.d/claude-code"
    if [ -f "$SUDOERS_FILE" ]; then
        rm -f "$SUDOERS_FILE"
        echo "  ✓ Passwordless sudo configuration removed"
    else
        echo "  ✓ No sudoers file found"
    fi
fi

echo ""
echo "Step 5: Remove AWS credential proxy"
echo "------------------------------------"

REMOVE_AWS_SCRIPT="$SCRIPT_DIR/remove-aws-credential-proxy.sh"

if [ -f "$REMOVE_AWS_SCRIPT" ]; then
    echo ""
    bash "$REMOVE_AWS_SCRIPT"
    echo ""
else
    echo "  Checking for AWS credential proxy artifacts..."

    AWS_SUDOERS="/etc/sudoers.d/claude-code-aws-credentials"
    if [ -f "$AWS_SUDOERS" ]; then
        rm -f "$AWS_SUDOERS"
        echo "  ✓ Removed $AWS_SUDOERS"
    else
        echo "  ✓ No AWS credential proxy sudoers file found"
    fi
fi

echo ""
echo "Step 6: Remove claude-code user (optional)"
echo "-----------------------------------------"

if id "$CLAUDE_USER" &>/dev/null; then
    echo ""
    echo "The $CLAUDE_USER user exists. Options:"
    echo "  1) Keep user (preserve home directory, can re-setup later)"
    echo "  2) Remove user but keep home directory"
    echo "  3) Remove user AND home directory (complete cleanup)"
    echo ""
    read -p "Choose [1/2/3] (default: 1): " -n 1 -r
    echo

    case $REPLY in
        2)
            echo "  Removing user $CLAUDE_USER (keeping home directory)"
            userdel "$CLAUDE_USER"
            echo "  ✓ User removed"
            ;;
        3)
            echo "  Removing user $CLAUDE_USER and home directory"
            userdel -r "$CLAUDE_USER"
            echo "  ✓ User and home directory removed"
            ;;
        *)
            echo "  ✓ Keeping user $CLAUDE_USER"
            ;;
    esac
else
    echo "  ✓ User $CLAUDE_USER does not exist"
fi

echo ""
echo "Step 7: Verification"
echo "-------------------"

if [ -n "$CONF_FILE" ] && [ -f "$CONF_FILE" ]; then
    first_dir=$(grep -v '^#' "$CONF_FILE" | grep -v '^[[:space:]]*$' | head -1)
    expanded_first="${first_dir/#\~/$HOME}"

    if [ -d "$expanded_first" ]; then
        echo "  Checking: $first_dir"

        # Check if ACL is gone
        if getfacl "$expanded_first" 2>/dev/null | grep -q "user:$CLAUDE_USER:"; then
            echo "  ⚠️  $CLAUDE_USER ACL still present (removal may have failed)"
        else
            echo "  ✓ $CLAUDE_USER ACL removed"
        fi

        # Check if main user default ACL is gone
        if getfacl "$expanded_first" 2>/dev/null | grep -q "default:user:$MAIN_USER:"; then
            echo "  ⚠️  $MAIN_USER default ACL still present"
        else
            echo "  ✓ $MAIN_USER default ACL removed"
        fi

        # Check if group ACL is gone
        if getfacl "$expanded_first" 2>/dev/null | grep -q "group:$CLAUDE_GROUP:"; then
            echo "  ⚠️  $CLAUDE_GROUP group ACL still present"
        else
            echo "  ✓ $CLAUDE_GROUP group ACL removed"
        fi

        # Check ownership unchanged
        owner=$(stat -c '%U:%G' "$expanded_first")
        echo "  ✓ Ownership: $owner (preserved)"
    fi
fi

# Success message
echo ""
echo "=================================================="
echo "✅ Cleanup Complete!"
echo "=================================================="
echo ""
echo "What was done:"
echo "  - ACLs removed from configured directories (including bidirectional entries)"
echo "  - gh CLI symlink and ACLs removed"
echo "  - $MAIN_USER removed from $CLAUDE_GROUP group"

if id "$CLAUDE_USER" &>/dev/null; then
    echo "  - $CLAUDE_USER user: kept (can be removed manually)"
else
    echo "  - $CLAUDE_USER user: removed"
fi

echo ""
echo "Next steps:"
echo "  - Log out and back in (to deactivate group membership)"
echo "  - Verify ACLs gone: getfacl ~/projects"
echo ""

if [ -f "$CONF_FILE" ]; then
    echo "Note: $CONF_FILE still exists"
    echo "      You can keep it for reference or delete it"
    echo ""
fi
