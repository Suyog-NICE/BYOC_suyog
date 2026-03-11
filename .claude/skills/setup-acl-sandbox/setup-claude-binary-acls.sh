#!/usr/bin/env bash
set -e

# Claude Binary ACL Setup Script
# Adds ACLs for claude-code user to access Claude Code binary
# Uses default ACLs to handle future versions automatically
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
echo "Claude Binary ACL Setup"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo ./setup-claude-binary-acls.sh"
    exit 1
fi

# Check if claude-code user exists
if ! id "$CLAUDE_USER" &>/dev/null; then
    echo "❌ User $CLAUDE_USER does not exist"
    echo "   Run setup-sandbox.sh first"
    exit 1
fi

# Detect claude binary location
echo "Step 1: Detecting Claude Code installation"
echo "-------------------------------------------"

# Try to find claude as the main user
CLAUDE_PATH=$(su - "$MAIN_USER" -c "which claude 2>/dev/null" || echo "")

if [ -z "$CLAUDE_PATH" ]; then
    echo "❌ Could not find claude binary"
    echo ""
    echo "Make sure Claude Code is installed:"
    echo "  npm install -g @claude/code"
    echo ""
    echo "Or specify path manually:"
    echo "  CLAUDE_PATH=/path/to/claude sudo -E ./setup-claude-binary-acls.sh"
    exit 1
fi

echo "  Found: $CLAUDE_PATH"

# Resolve symlinks to get actual binary location
REAL_CLAUDE_PATH=$(readlink -f "$CLAUDE_PATH")
echo "  Real path: $REAL_CLAUDE_PATH"

# Get the directory containing versions
CLAUDE_VERSIONS_DIR=$(dirname "$REAL_CLAUDE_PATH")
CLAUDE_SHARE_DIR=$(dirname "$CLAUDE_VERSIONS_DIR")
CLAUDE_BIN_DIR=$(dirname "$CLAUDE_PATH")
CLAUDE_LOCAL_DIR=$(dirname "$CLAUDE_BIN_DIR")

echo ""
echo "  Directory structure:"
echo "    ~/.local:          $CLAUDE_LOCAL_DIR"
echo "    ~/.local/bin:      $CLAUDE_BIN_DIR"
echo "    ~/.local/share:    $(dirname "$CLAUDE_SHARE_DIR")"
echo "    claude directory:  $CLAUDE_SHARE_DIR"
echo "    versions directory: $CLAUDE_VERSIONS_DIR"
echo ""

# Step 2: Add traverse permissions on parent directories
echo "Step 2: Adding traverse (x) permissions on parent directories"
echo "------------------------------------------------------------"

# Get home directory
HOME_DIR=$(eval echo ~"$MAIN_USER")

# Directories that need traverse permission (including home directory)
directories_to_traverse=(
    "$HOME_DIR"                        # /home/user (CRITICAL!)
    "$CLAUDE_LOCAL_DIR"                # ~/.local
    "$CLAUDE_BIN_DIR"                  # ~/.local/bin
    "$(dirname "$CLAUDE_SHARE_DIR")"   # ~/.local/share
    "$CLAUDE_SHARE_DIR"                # ~/.local/share/claude
    "$CLAUDE_VERSIONS_DIR"             # ~/.local/share/claude/versions
)

for dir in "${directories_to_traverse[@]}"; do
    if [ -d "$dir" ]; then
        echo "  Processing: $dir"

        # Add traverse permission (execute only, no read)
        if setfacl -m "u:$CLAUDE_USER:x" "$dir" 2>&1; then
            echo "    ✓ Traverse permission added"
        else
            echo "    ❌ Failed to add traverse permission"
            exit 1
        fi
    fi
done

echo ""

# Step 3: Add recursive and default ACLs on claude directory
echo "Step 3: Adding recursive ACLs on Claude directory"
echo "------------------------------------------------"
echo "  This ensures all current and future versions are accessible"
echo ""

# Add recursive ACLs to entire claude directory and versions
for dir in "$CLAUDE_SHARE_DIR" "$CLAUDE_VERSIONS_DIR"; do
    if [ -d "$dir" ]; then
        echo "  Processing: $dir"

        # Add recursive ACLs for existing files
        echo "    - Adding recursive rx permissions..."
        if setfacl -R -m "u:$CLAUDE_USER:rx" "$dir" 2>&1; then
            echo "      ✓ Recursive ACLs applied"
        else
            echo "      ❌ Failed to apply recursive ACLs"
            exit 1
        fi

        # Add default ACLs for future files (inheritance)
        echo "    - Adding default rx permissions (inheritance)..."
        if setfacl -R -d -m "u:$CLAUDE_USER:rx" "$dir" 2>&1; then
            echo "      ✓ Default ACLs applied"
        else
            echo "      ❌ Failed to apply default ACLs"
            exit 1
        fi
    fi
done

echo ""

# Step 4: Add ACL on the symlink in ~/.local/bin
echo "Step 4: Adding ACL on claude symlink"
echo "------------------------------------"

if [ -L "$CLAUDE_PATH" ] || [ -f "$CLAUDE_PATH" ]; then
    echo "  Processing: $CLAUDE_PATH"

    # Add read/execute permission on symlink
    if setfacl -m "u:$CLAUDE_USER:rx" "$CLAUDE_PATH" 2>&1; then
        echo "    ✓ ACL added"
    else
        echo "    ❌ Failed to add ACL"
        exit 1
    fi
fi

echo ""

# Step 5: Create system-wide symlink in /usr/local/bin
echo "Step 5: Creating system-wide symlink"
echo "------------------------------------"
echo ""
echo "  Creating symlink so claude is found in standard PATH"
echo "  for all users (avoids '~/.local/bin not in PATH' warning)"
echo ""

SYSTEM_LINK="/usr/local/bin/claude"

if [ -L "$SYSTEM_LINK" ]; then
    existing_target=$(readlink -f "$SYSTEM_LINK")
    if [ "$existing_target" = "$REAL_CLAUDE_PATH" ] || [ "$(readlink "$SYSTEM_LINK")" = "$CLAUDE_PATH" ]; then
        echo "  ✓ Symlink already exists and points to correct target"
    else
        echo "  ⚠️  Symlink exists but points to: $(readlink "$SYSTEM_LINK")"
        echo "  Updating to: $CLAUDE_PATH"
        ln -sf "$CLAUDE_PATH" "$SYSTEM_LINK"
        echo "  ✓ Symlink updated"
    fi
elif [ -f "$SYSTEM_LINK" ]; then
    echo "  ⚠️  /usr/local/bin/claude exists as a regular file, skipping"
    echo "     Remove it manually if you want the symlink instead"
else
    ln -s "$CLAUDE_PATH" "$SYSTEM_LINK"
    echo "  ✓ Created: $SYSTEM_LINK -> $CLAUDE_PATH"
fi

echo ""

# Step 6: Verify access
echo "Step 6: Verifying claude-code user can access binary"
echo "----------------------------------------------------"

# Test if claude-code can execute claude
if su - "$CLAUDE_USER" -c "$CLAUDE_PATH --version" >/dev/null 2>&1; then
    version=$(su - "$CLAUDE_USER" -c "$CLAUDE_PATH --version" 2>&1 | head -1)
    echo "  ✅ SUCCESS: claude-code user can execute claude"
    echo "  Version: $version"
else
    echo "  ❌ FAILED: claude-code user cannot execute claude"
    echo ""
    echo "Debug information:"
    echo "  Check ACLs: getfacl $CLAUDE_PATH"
    echo "  Check parent: getfacl $CLAUDE_BIN_DIR"
    exit 1
fi

echo ""
echo "=================================================="
echo "✅ Claude Binary ACLs Configured!"
echo "=================================================="
echo ""
echo "Key points:"
echo "  • Current version: accessible ✓"
echo "  • Future versions: will inherit permissions automatically ✓"
echo "  • Directory structure: traverse permissions added ✓"
echo ""
echo "When new Claude Code versions are installed, they will"
echo "automatically inherit the correct ACLs from the parent"
echo "directory's default ACLs."
echo ""
echo "To verify ACLs:"
echo "  getfacl $CLAUDE_SHARE_DIR"
echo "  (look for 'default:user:claude-code:r-x')"
echo ""
