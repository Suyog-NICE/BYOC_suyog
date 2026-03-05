#!/usr/bin/env bash

# Adds your default user into the same group with the sandboxed user.
# Note that on Mac, this alone is senseless (you can still only read other user's files, even if in the same group),
# but we keep it here because we are hoping to solve this in the future with umask.

setup_group_membership() {
    if dseditgroup -o checkmember -m "$MAIN_USER" "$CLAUDE_GROUP" >/dev/null 2>&1; then
        echo "  $MAIN_USER is already a member"
    else
        dseditgroup -o edit -a "$MAIN_USER" -t user "$CLAUDE_GROUP"
        echo "  Added (log out and back in to activate)"
    fi
    echo ""
}

remove_group_membership() {
    if dseditgroup -o checkmember -m "$MAIN_USER" "$CLAUDE_GROUP" >/dev/null 2>&1; then
        dseditgroup -o edit -d "$MAIN_USER" -t user "$CLAUDE_GROUP"
        echo "  Removed (log out and back in to take effect)"
    else
        echo "  Not a member of $CLAUDE_GROUP (or group doesn't exist)"
    fi
    echo ""
}
