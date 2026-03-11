#!/usr/bin/env bash
set -e

# Claude Code Passwordless Sudo Setup
# Standalone script for configuring passwordless sudo access
# Linux only — part of the ACL sandbox skill

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo "   The ACL sandbox relies on Linux-specific tools (setfacl/getfacl)."
    echo "   A separate macOS-compatible skill will be available in the future."
    exit 1
fi

CLAUDE_USER="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"
SUDOERS_FILE="/etc/sudoers.d/claude-code"

echo "=================================================="
echo "Claude Code Passwordless Sudo Setup"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo ./setup-passwordless-sudo.sh"
    exit 1
fi

# Check if claude-code user exists
if ! id "$CLAUDE_USER" &>/dev/null; then
    echo "❌ User $CLAUDE_USER does not exist"
    echo ""
    echo "Please run setup-sandbox.sh first to create the ACL sandbox"
    exit 1
fi

echo "Setting up passwordless sudo for $MAIN_USER to run claude as $CLAUDE_USER"
echo ""

# Check if sudoers file already exists
if [ -f "$SUDOERS_FILE" ]; then
    echo "⚠️  Sudoers file already exists: $SUDOERS_FILE"
    echo ""
    cat "$SUDOERS_FILE"
    echo ""
    read -p "Overwrite existing configuration? (y/N) " -n 1 -r
    echo

    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo ""
        echo "Keeping existing configuration. Exiting."
        exit 0
    fi
    echo ""
fi

# Try multiple locations for claude binary
CLAUDE_BIN=""

echo "Searching for claude binary..."
for path in \
    "/usr/local/bin/claude" \
    "/home/$MAIN_USER/.local/bin/claude" \
    "/usr/bin/claude" \
    "$(su - "$MAIN_USER" -c 'command -v claude' 2>/dev/null)"; do

    if [ -n "$path" ] && [ -f "$path" ] && [ -x "$path" ]; then
        CLAUDE_BIN="$path"
        echo "  ✓ Found: $CLAUDE_BIN"
        break
    fi
done

if [ -z "$CLAUDE_BIN" ]; then
    echo "  ⚠️  Could not find claude binary automatically"
    echo ""
    echo "  Checked locations:"
    echo "    - /home/$MAIN_USER/.local/bin/claude"
    echo "    - /usr/local/bin/claude"
    echo "    - /usr/bin/claude"
    echo ""
    read -p "  Enter full path to claude binary: " CLAUDE_BIN

    if [ -z "$CLAUDE_BIN" ]; then
        echo ""
        echo "❌ No path provided, exiting"
        exit 1
    elif [ ! -f "$CLAUDE_BIN" ] || [ ! -x "$CLAUDE_BIN" ]; then
        echo ""
        echo "❌ File not found or not executable: $CLAUDE_BIN"
        exit 1
    fi
fi

echo ""
echo "Creating sudoers configuration..."

# Get the directory containing claude binary
CLAUDE_BIN_DIR=$(dirname "$CLAUDE_BIN")

# Create sudoers file with PATH configuration
cat > /tmp/claude-code-sudoers <<EOF
# Allow $MAIN_USER to run claude as claude-code user without password
# and preserve/set PATH to include claude binary location
Defaults:$MAIN_USER env_keep += "CLAUDE_DANGEROUSLY_SKIP_PERMISSIONS AWS_VAULT_BACKEND AWS_VAULT_PROMPT"
Defaults>claude-code secure_path="/home/$CLAUDE_USER/.local/bin:$CLAUDE_BIN_DIR:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
$MAIN_USER ALL=(claude-code) NOPASSWD: $CLAUDE_BIN
EOF

# Install and verify
if install -m 0440 /tmp/claude-code-sudoers "$SUDOERS_FILE"; then
    if visudo -c -f "$SUDOERS_FILE" >/dev/null 2>&1; then
        echo "  ✓ Sudoers file created: $SUDOERS_FILE"
        rm -f /tmp/claude-code-sudoers
    else
        echo "  ❌ Sudoers syntax error, removing file"
        rm -f "$SUDOERS_FILE" /tmp/claude-code-sudoers
        exit 1
    fi
else
    echo "  ❌ Failed to create sudoers file"
    rm -f /tmp/claude-code-sudoers
    exit 1
fi

echo ""
echo "=================================================="
echo "✅ Passwordless Sudo Configured!"
echo "=================================================="
echo ""
echo "Configuration:"
echo "  - Passwordless sudo for $MAIN_USER to run claude as claude-code"
echo "  - PATH includes: $CLAUDE_BIN_DIR"
echo "  - CLAUDE_DANGEROUSLY_SKIP_PERMISSIONS, AWS_VAULT_BACKEND, AWS_VAULT_PROMPT preserved"
echo ""

# Check if alias already exists in shell config
ALIAS_LINE="alias claude='sudo -u claude-code claude'"
ALIAS_EXISTS=false

for rc_file in "/home/$MAIN_USER/.bashrc" "/home/$MAIN_USER/.zshrc"; do
    if [ -f "$rc_file" ]; then
        if grep -q "alias claude='sudo -u claude-code" "$rc_file" 2>/dev/null; then
            echo "✓ Alias already exists in $rc_file"
            ALIAS_EXISTS=true
        fi
    fi
done

if [ "$ALIAS_EXISTS" = false ]; then
    echo "Optionally add this alias to ~/.bashrc or ~/.zshrc:"
    echo ""
    echo "  $ALIAS_LINE"
    echo ""
    echo "This allows you to just type 'claude' instead of the full command."
    echo ""
fi

echo "Usage:"
echo ""
echo "  Direct command (no alias needed):"
echo "    sudo -u claude-code claude"
echo ""
echo "  With alias (if configured):"
echo "    claude"
echo ""
echo "Both will:"
echo "  - Run as the claude-code user (ACL sandbox)"
echo "  - No password prompt"
echo "  - Have access to claude binary in PATH"
echo ""
