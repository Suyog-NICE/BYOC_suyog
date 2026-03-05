#!/usr/bin/env bash

# Whenever Claude edits a file, it steals its ownership from you.
# This creates an exception for `sudo` that allows Claude to `chown` the file back to you.
# Note that you still have to ask Claude to do it - e.g. via a hook in your .claude/settings.local.json, see below.

CHOWN_SUDOERS_FILE="/etc/sudoers.d/claude-code-chown"

setup_chown_hook() {
    require_main_user

    if [ -f "$CHOWN_SUDOERS_FILE" ]; then
        echo "  Sudoers already configured: $CHOWN_SUDOERS_FILE (skipping)"
    else
        cat > /tmp/claude-code-chown-sudoers <<EOF
# Allow claude-code to chown files back to $MAIN_USER
# ACLs restrict where claude-code can write; this just fixes ownership
$CLAUDE_USER ALL=(root) NOPASSWD: /usr/sbin/chown ${MAIN_USER}\:staff *
EOF

        install -m 0440 /tmp/claude-code-chown-sudoers "$CHOWN_SUDOERS_FILE"
        rm -f /tmp/claude-code-chown-sudoers
        echo "  Sudoers file created: $CHOWN_SUDOERS_FILE"
    fi

    echo ""

    local TEST_FILE="/tmp/claude-chown-test-$$"
    touch "$TEST_FILE"
    local TEST_RESULT
    TEST_RESULT=$(sudo -u "$CLAUDE_USER" sudo -n /usr/sbin/chown "${MAIN_USER}:staff" "$TEST_FILE" 2>&1; echo "exit:$?")
    rm -f "$TEST_FILE"

    if echo "$TEST_RESULT" | grep -q "exit:0"; then
        echo "  sudo test: OK ($CLAUDE_USER can chown files to $MAIN_USER)"
    else
        echo "  sudo test: FAILED"
        echo "  $TEST_RESULT"
        return 1
    fi

    echo ""
    echo "What was installed:"
    echo "  Sudoers: $CHOWN_SUDOERS_FILE"
    echo "  Allows: $CLAUDE_USER -> sudo chown $MAIN_USER:staff <file>"
    echo ""
    echo "Next step: Add this hook to your .claude/settings.json:"
    echo ""
    echo '  "hooks": {'
    echo '    "PostToolUse": ['
    echo '      {'
    echo '        "matcher": "Edit|Write|NotebookEdit",'
    echo '        "hooks": ['
    echo '          {'
    echo '            "type": "command",'
    echo "            \"command\": \"jq -r '.tool_input.file_path // empty' | xargs -I{} sudo /usr/sbin/chown ${MAIN_USER}:staff {} 2>/dev/null || true\""
    echo '          }'
    echo '        ]'
    echo '      }'
    echo '    ]'
    echo '  }'
    echo ""
    echo "Then restart Claude Code for the hook to take effect."
    echo ""
}

remove_chown_hook() {
    if [ -f "$CHOWN_SUDOERS_FILE" ]; then
        rm -f "$CHOWN_SUDOERS_FILE"
        echo "  Removed: $CHOWN_SUDOERS_FILE"
    else
        echo "  Sudoers file not found: $CHOWN_SUDOERS_FILE (already removed)"
    fi

    echo ""

    echo "Remember to also remove the hook from .claude/settings.json:"
    echo '  Remove the PostToolUse hook matching "Edit|Write|NotebookEdit"'
}
