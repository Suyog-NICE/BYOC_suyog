#!/bin/bash
set -e

# AWS Credential Proxy Setup for Claude Code ACL Sandbox
# Configures the credential wrapper script and sudoers entry
# Linux only — part of the ACL sandbox skill
#
# This allows the claude-code user to obtain temporary AWS session credentials
# by running aws-vault as the main user, without direct access to the
# credential backend (secret-service on Linux).

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is Linux-only and cannot run on $(uname -s)."
    echo "   The ACL sandbox relies on Linux-specific tools (setfacl/getfacl)."
    echo "   A separate macOS-compatible skill will be available in the future."
    exit 1
fi

CLAUDE_USER="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"
SUDOERS_FILE="/etc/sudoers.d/claude-code-aws-credentials"

echo "=================================================="
echo "AWS Credential Proxy Setup"
echo "=================================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ This script must be run with sudo"
    echo "   Usage: sudo ./setup-aws-credential-proxy.sh"
    exit 1
fi

# Check if claude-code user exists
if ! id "$CLAUDE_USER" &>/dev/null; then
    echo "❌ User $CLAUDE_USER does not exist"
    echo ""
    echo "Please run setup-sandbox.sh first to create the ACL sandbox"
    exit 1
fi

# Check prerequisites
echo "Checking prerequisites..."
echo ""

if ! command -v aws-vault &>/dev/null; then
    echo "❌ aws-vault not found in PATH"
    echo "   Install: https://github.com/99designs/aws-vault"
    exit 1
fi
echo "  ✓ aws-vault found at $(which aws-vault)"

if ! command -v jq &>/dev/null; then
    echo "❌ jq not found in PATH"
    echo "   Install: sudo apt install jq  (Linux) or brew install jq (macOS)"
    exit 1
fi
echo "  ✓ jq found at $(which jq)"

echo ""
echo "Main user: $MAIN_USER"
echo ""

# Determine default AWS profile
DEFAULT_PROFILE="${AWS_DEFAULT_PROFILE:-be-eu1}"
echo "Default profile: $DEFAULT_PROFILE"
echo ""

read -p "Use '$DEFAULT_PROFILE' as default AWS profile? (Y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Nn]$ ]]; then
    read -p "Enter default AWS profile name: " DEFAULT_PROFILE
    if [[ ! "$DEFAULT_PROFILE" =~ ^[a-zA-Z0-9_-]+$ ]]; then
        echo "❌ Invalid profile name"
        exit 1
    fi
fi

echo ""

# Step 1: Verify the wrapper script
echo "Step 1: Verifying credential proxy script"
echo "--------------------------------------------"

# The wrapper script lives in the scripts/ directory at the repo root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
INSTALL_PATH="$REPO_ROOT/scripts/get-aws-credentials.sh"

if [ ! -f "$INSTALL_PATH" ]; then
    echo "❌ Script not found: $INSTALL_PATH"
    exit 1
fi

# The script auto-detects MAIN_USER from repo directory ownership
# and DEFAULT_PROFILE from AWS_DEFAULT_PROFILE env var (fallback: be-eu1)
# No placeholder substitution needed.
DETECTED_OWNER="$(stat -c '%U' "$REPO_ROOT" 2>/dev/null || stat -f '%Su' "$REPO_ROOT" 2>/dev/null)"
echo "  Repo owner (auto-detected): $DETECTED_OWNER"
echo "  Default profile: $DEFAULT_PROFILE"

# Ensure executable
chmod 755 "$INSTALL_PATH"
echo "  ✓ Script ready: $INSTALL_PATH"

echo ""

# Step 2: Configure sudoers
echo "Step 2: Configuring sudoers entry"
echo "---------------------------------"

# Resolve to absolute path for sudoers
INSTALL_PATH_ABS="$(cd "$(dirname "$INSTALL_PATH")" && pwd)/$(basename "$INSTALL_PATH")"

if [ -f "$SUDOERS_FILE" ]; then
    echo "⚠️  Sudoers file already exists: $SUDOERS_FILE"
    echo ""
    cat "$SUDOERS_FILE"
    echo ""
    read -p "Overwrite? (y/N) " -n 1 -r
    echo

    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "  Keeping existing sudoers configuration."
        echo ""
    fi
fi

# Create sudoers entry
cat > /tmp/claude-code-aws-sudoers <<EOF
# Allow claude-code to run AWS credential proxy as $MAIN_USER
# This enables claude-code to obtain temporary AWS session credentials
$CLAUDE_USER ALL=($MAIN_USER) NOPASSWD: $INSTALL_PATH_ABS
EOF

# Install and validate
if install -m 0440 /tmp/claude-code-aws-sudoers "$SUDOERS_FILE"; then
    if visudo -c -f "$SUDOERS_FILE" >/dev/null 2>&1; then
        echo "  ✓ Sudoers file created: $SUDOERS_FILE"
        rm -f /tmp/claude-code-aws-sudoers
    else
        echo "  ❌ Sudoers syntax error, removing file"
        rm -f "$SUDOERS_FILE" /tmp/claude-code-aws-sudoers
        exit 1
    fi
else
    echo "  ❌ Failed to create sudoers file"
    rm -f /tmp/claude-code-aws-sudoers
    exit 1
fi

echo ""

# Step 3: Test the proxy
echo "Step 3: Testing credential proxy"
echo "---------------------------------"

echo "  Testing as $MAIN_USER..."
if su - "$MAIN_USER" -c "$INSTALL_PATH_ABS $DEFAULT_PROFILE" >/dev/null 2>&1; then
    echo "    ✓ Works as $MAIN_USER"
else
    echo "    ⚠️  Failed as $MAIN_USER (MFA may be needed, or session expired)"
    echo "    This is normal if MFA is required and no cached session exists"
fi

echo "  Testing as $CLAUDE_USER..."
if su - "$CLAUDE_USER" -c "$INSTALL_PATH_ABS $DEFAULT_PROFILE" >/dev/null 2>&1; then
    echo "    ✓ Works as $CLAUDE_USER (via sudo)"
else
    echo "    ⚠️  Failed as $CLAUDE_USER"
    echo "    This may be normal if MFA is required"
    echo "    Run manually to test: sudo -u $CLAUDE_USER $INSTALL_PATH_ABS $DEFAULT_PROFILE"
fi

echo ""

# Success
echo "=================================================="
echo "✅ AWS Credential Proxy Configured!"
echo "=================================================="
echo ""
echo "Installed:"
echo "  Script: $INSTALL_PATH_ABS"
echo "  Sudoers: $SUDOERS_FILE"
echo ""
echo "Usage:"
echo "  $INSTALL_PATH_ABS                    # Uses default profile: $DEFAULT_PROFILE"
echo "  $INSTALL_PATH_ABS some-other-profile # Specify profile"
echo ""
echo "For .claude/settings.json or .claude/settings.local.json:"
echo "  \"awsCredentialExport\": \"$INSTALL_PATH_ABS $DEFAULT_PROFILE\""
echo ""
echo "This command works for both users:"
echo "  - As $MAIN_USER: executes aws-vault directly"
echo "  - As $CLAUDE_USER: re-invokes via sudo as $MAIN_USER"
echo ""
