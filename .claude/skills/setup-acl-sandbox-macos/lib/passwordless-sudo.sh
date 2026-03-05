#!/usr/bin/env bash

# Creates an exception for `sudo` so that you can run Claude on behalf of the sandboxed user,
# without the need to type your password every time.

SUDO_SUDOERS_FILE="/etc/sudoers.d/claude-code"

setup_passwordless_sudo() {
    if [ -f "$SUDO_SUDOERS_FILE" ]; then
        echo "  Sudoers already configured: $SUDO_SUDOERS_FILE (skipping)"
        return 0
    fi

    local CLAUDE_BIN
    CLAUDE_BIN=$(which claude 2>/dev/null || echo "")

    if [ -z "$CLAUDE_BIN" ]; then
        echo "claude not found in PATH"
        echo "  Install: brew install claude-code"
        return 1
    fi
    echo "  Found claude: $CLAUDE_BIN"

    local CLAUDE_BIN_DIR
    CLAUDE_BIN_DIR=$(dirname "$CLAUDE_BIN")

    echo ""
    echo "Creating sudoers configuration..."

    cat > /tmp/claude-code-sudoers <<EOF
# Allow $MAIN_USER to run claude as claude-code user without password
# and preserve/set PATH to include claude binary location
Defaults:$MAIN_USER env_keep += "CLAUDE_DANGEROUSLY_SKIP_PERMISSIONS"
Defaults>claude-code secure_path="$CLAUDE_BIN_DIR:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
$MAIN_USER ALL=(claude-code) NOPASSWD: $CLAUDE_BIN
EOF

    install -m 0440 /tmp/claude-code-sudoers "$SUDO_SUDOERS_FILE"
    rm -f /tmp/claude-code-sudoers
    echo "  Sudoers file created: $SUDO_SUDOERS_FILE"

    echo ""
    echo "Configuration:"
    echo "  Passwordless sudo for $MAIN_USER to run claude as $CLAUDE_USER"
    echo "  PATH includes: $CLAUDE_BIN_DIR"
    echo "  CLAUDE_DANGEROUSLY_SKIP_PERMISSIONS variable preserved"
    echo ""
}

remove_passwordless_sudo() {
    if [ -f "$SUDO_SUDOERS_FILE" ]; then
        rm -f "$SUDO_SUDOERS_FILE"
        echo "  Removed: $SUDO_SUDOERS_FILE"
    else
        echo "  Sudoers file not found: $SUDO_SUDOERS_FILE (already removed)"
    fi
}
