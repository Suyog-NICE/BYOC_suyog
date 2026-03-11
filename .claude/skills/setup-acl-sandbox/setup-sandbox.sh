#!/usr/bin/env bash
set -e

# Claude Code ACL Sandbox Setup Script
# Uses standard ACL format with setfacl -M (modify-file)
# Linux only — relies on setfacl, getfacl, useradd, groupadd, usermod, getent, stat -c

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo ""
    echo "It relies on Linux-specific tools:"
    echo "  - setfacl / getfacl (Linux ACL tools — not available on macOS)"
    echo "  - useradd / groupadd / usermod (Linux user management)"
    echo "  - getent (Linux name service)"
    echo "  - Linux-style stat -c flags"
    echo ""
    echo "macOS uses a completely different ACL system (chmod +a) and"
    echo "different user management (dscl, sysadminctl)."
    echo "A separate macOS-compatible skill will be available in the future."
    exit 1
fi

CLAUDE_USER="claude-code"
CLAUDE_GROUP="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"
DIRS_CONFIG="./claude-permissions.conf"
ACL_ENTRIES="./claude-acl-entries.acl"

echo "=================================================="
echo "Claude Code ACL Sandbox Setup"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo -E ./setup-sandbox.sh"
    echo "   The -E flag preserves your environment (needed for AWS credential proxy setup)"
    exit 1
fi

# Check that sudo -E was used (environment preserved).
# With plain sudo, HOME is reset to /root; with sudo -E it stays as the user's home.
EXPECTED_HOME="$(eval echo ~${MAIN_USER})"
if [ "$HOME" != "$EXPECTED_HOME" ]; then
    echo "❌ This script must be run with sudo -E (not plain sudo)"
    echo "   sudo -E preserves your environment variables (e.g. AWS_VAULT_BACKEND)"
    echo "   which are required for the AWS credential proxy setup."
    echo ""
    echo "   Usage: sudo -E ./setup-sandbox.sh"
    exit 1
fi

# Check if configuration files exist
if [ ! -f "$DIRS_CONFIG" ]; then
    echo "❌ Directories configuration file not found: $DIRS_CONFIG"
    echo ""
    echo "Please create it first:"
    echo "  cp claude-permissions.conf.dist claude-permissions.conf"
    echo "  nano claude-permissions.conf  # Edit USERNAME and paths"
    exit 1
fi

if [ ! -f "$ACL_ENTRIES" ]; then
    echo "❌ ACL entries file not found: $ACL_ENTRIES"
    echo "   This file should exist with standard ACL entries."
    exit 1
fi

# Check if config still has USERNAME placeholder
if grep -q "/home/USERNAME/" "$DIRS_CONFIG"; then
    echo "❌ Configuration still contains 'USERNAME' placeholder"
    echo ""
    echo "Please edit $DIRS_CONFIG and replace USERNAME with your actual username"
    echo "  Your username: $MAIN_USER"
    exit 1
fi

echo "✓ Configuration files found"
echo "  Directories: $DIRS_CONFIG"
echo "  ACL entries: $ACL_ENTRIES"
echo ""

# Step 1: Create group and user
echo "Step 1: Creating claude-code user and group"
echo "-------------------------------------------"

# Create group first if it doesn't exist
if getent group "$CLAUDE_GROUP" >/dev/null 2>&1; then
    echo "✓ Group $CLAUDE_GROUP already exists"
else
    echo "  Creating group: $CLAUDE_GROUP"
    groupadd -r "$CLAUDE_GROUP"
    echo "✓ Group created"
fi

# Create user
if id "$CLAUDE_USER" &>/dev/null; then
    echo "✓ User $CLAUDE_USER already exists"
else
    echo "  Creating user: $CLAUDE_USER"
    useradd -r -m -d "/home/$CLAUDE_USER" -s /bin/bash -g "$CLAUDE_GROUP" "$CLAUDE_USER"
    echo "✓ User created"
fi

# Add claude-code user to docker group if it exists
if getent group docker >/dev/null 2>&1; then
    if groups "$CLAUDE_USER" | grep -q docker; then
        echo "✓ Already in docker group"
    else
        usermod -a -G docker "$CLAUDE_USER"
        echo "✓ Added to docker group (can run docker commands)"
    fi
else
    echo "⚠️  Docker group not found - docker may not be installed"
fi

# Step 2: Add main user to claude-code group
echo ""
echo "Step 2: Adding $MAIN_USER to $CLAUDE_GROUP group"
echo "------------------------------------------------"

if groups "$MAIN_USER" | grep -q "$CLAUDE_GROUP"; then
    echo "✓ Already a member"
else
    usermod -a -G "$CLAUDE_GROUP" "$MAIN_USER"
    echo "✓ Added to group (log out and back in to activate)"
fi

# Step 3: Apply ACLs using standard setfacl -M
echo ""
echo "Step 3: Applying ACL permissions"
echo "--------------------------------"

# Read directories from config (skip comments and blank lines)
directories=$(grep -v '^#' "$DIRS_CONFIG" | grep -v '^[[:space:]]*$' || true)

if [ -z "$directories" ]; then
    echo "❌ No directories found in $DIRS_CONFIG"
    exit 1
fi

# Check all directories exist first
echo "  Checking directories..."
all_exist=true
while IFS= read -r dir; do
    # Trim whitespace
    dir=$(echo "$dir" | xargs)

    if [ -d "$dir" ]; then
        echo "    ✓ $dir"
    else
        echo "    ❌ Directory does not exist: $dir"
        all_exist=false
    fi
done <<< "$directories"

if [ "$all_exist" = false ]; then
    echo ""
    echo "❌ Some directories don't exist. Please:"
    echo "   1. Create missing directories"
    echo "   2. Run this script again"
    exit 1
fi

echo ""
echo "  Applying ACLs using setfacl -M (standard format)..."

# Apply ACLs to each directory using setfacl -M
failed=false
while IFS= read -r dir; do
    # Trim whitespace
    dir=$(echo "$dir" | xargs)

    echo "    Processing: $dir"

    # Apply ACL entries from file using standard setfacl -M
    if setfacl -R -M "$ACL_ENTRIES" "$dir" 2>&1; then
        echo "      ✓ ACLs applied"
    else
        echo "      ❌ Failed to apply ACLs"
        failed=true
    fi
done <<< "$directories"

if [ "$failed" = true ]; then
    echo ""
    echo "❌ Some ACLs failed to apply"
    exit 1
else
    echo ""
    echo "✓ All ACLs applied successfully"
fi

# Step 4: Verify
echo ""
echo "Step 4: Verifying setup"
echo "----------------------"

# Check first directory from config
first_dir=$(echo "$directories" | head -1 | xargs)

if [ -d "$first_dir" ]; then
    # Check ownership unchanged
    owner=$(stat -c '%U:%G' "$first_dir")
    echo "  Directory: $first_dir"
    echo "  Owner: $owner (preserved ✓)"

    # Check ACL present
    if ls -ld "$first_dir" | grep -q "+"; then
        echo "  ACL: Present ✓"
    else
        echo "  ACL: ⚠️  Not detected (may still work)"
    fi

    # Check specific ACL entry
    if getfacl "$first_dir" 2>/dev/null | grep -q "user:$CLAUDE_USER:"; then
        perms=$(getfacl "$first_dir" 2>/dev/null | grep "user:$CLAUDE_USER:" | head -1)
        echo "  Permissions: $perms ✓"
    else
        echo "  Permissions: ⚠️  ACL entry not found"
    fi
fi

# Step 5: Configure Claude binary ACLs (automatic)
echo ""
echo "Step 5: Configure Claude Code binary ACLs"
echo "----------------------------------------"
echo ""
echo "Configuring ACLs for Claude Code binary..."
echo "  - Traverse permissions on ~/.local directories"
echo "  - Recursive ACLs on current Claude installation"
echo "  - Default ACLs for future versions (automatic inheritance)"
echo ""

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_ACL_SCRIPT="$SCRIPT_DIR/setup-claude-binary-acls.sh"

if [ -f "$CLAUDE_ACL_SCRIPT" ]; then
    # Run the separate script (it's already running as root)
    if bash "$CLAUDE_ACL_SCRIPT"; then
        echo ""
        echo "✓ Claude binary ACLs configured successfully"
    else
        echo ""
        echo "⚠️  Failed to configure Claude binary ACLs"
        echo "   You can run it manually later:"
        echo "     sudo ./setup-claude-binary-acls.sh"
    fi
else
    echo "  ❌ Could not find setup-claude-binary-acls.sh"
    echo "  Expected location: $CLAUDE_ACL_SCRIPT"
    echo ""
    echo "  You can run it manually later:"
    echo "    sudo ./setup-claude-binary-acls.sh"
fi

# Step 6: Optional passwordless sudo configuration
echo ""
echo "Step 6: Configure passwordless sudo (optional)"
echo "--------------------------------------------"
echo ""
echo "Would you like to configure passwordless sudo for running claude"
echo "as $CLAUDE_USER? This avoids entering password each time."
echo ""
read -p "Configure passwordless sudo? (y/N) " -n 1 -r
echo

if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo ""
    echo "Running passwordless sudo setup script..."
    echo ""

    # Get the directory where this script is located
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    PASSWORDLESS_SCRIPT="$SCRIPT_DIR/setup-passwordless-sudo.sh"

    if [ -f "$PASSWORDLESS_SCRIPT" ]; then
        # Run the separate script (it's already running as root)
        bash "$PASSWORDLESS_SCRIPT"
    else
        echo "  ❌ Could not find setup-passwordless-sudo.sh"
        echo "  Expected location: $PASSWORDLESS_SCRIPT"
        echo ""
        echo "  You can run it manually later:"
        echo "    sudo ./setup-passwordless-sudo.sh"
    fi
else
    echo ""
    echo "  ⚠️  Skipped - you'll need to enter password each time"
    echo ""
    echo "  To configure passwordless sudo later, run:"
    echo "    sudo ./setup-passwordless-sudo.sh"
    echo ""
    echo "  Or see SKILL.md for manual configuration"
fi

# Step 7: Optional AWS credential proxy configuration
echo ""
echo "Step 7: Configure AWS credential proxy (optional)"
echo "-------------------------------------------------"
echo ""
echo "Would you like to configure the AWS credential proxy?"
echo "This allows $CLAUDE_USER to obtain AWS session credentials"
echo "via aws-vault running as $MAIN_USER."
echo ""
read -p "Configure AWS credential proxy? (y/N) " -n 1 -r
echo

if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo ""
    echo "Running AWS credential proxy setup..."
    echo ""

    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    AWS_PROXY_SCRIPT="$SCRIPT_DIR/setup-aws-credential-proxy.sh"

    if [ -f "$AWS_PROXY_SCRIPT" ]; then
        bash "$AWS_PROXY_SCRIPT"
    else
        echo "  ❌ Could not find setup-aws-credential-proxy.sh"
        echo "  Expected location: $AWS_PROXY_SCRIPT"
        echo ""
        echo "  You can run it manually later:"
        echo "    sudo -E ./setup-aws-credential-proxy.sh"
    fi
else
    echo ""
    echo "  Skipped - AWS credential proxy not configured"
    echo ""
    echo "  To configure later, run:"
    echo "    sudo -E ./setup-aws-credential-proxy.sh"
fi

# Success message
echo ""
echo "=================================================="
echo "✅ Setup Complete!"
echo "=================================================="
echo ""
echo "Next steps:"
echo ""
echo "1. LOG OUT AND BACK IN (required for group membership)"
echo ""
echo "2. Test access:"
echo "   sudo -u $CLAUDE_USER bash"
echo "   touch ~/projects/test-file"
echo "   exit"
echo ""
echo "3. Run Claude Code:"
echo "   sudo -u $CLAUDE_USER claude"
echo ""
echo "   Or with disabled sandbox (now safer):"
echo "   sudo -u $CLAUDE_USER claude --dangerously-skip-permissions"
echo ""
echo "Verification:"
echo "  - Your files remain owned by $MAIN_USER"
echo "  - $CLAUDE_USER has access via ACLs (standard format)"
echo "  - System directories remain protected"
echo ""
