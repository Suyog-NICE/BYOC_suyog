#!/usr/bin/env bash

# Creates an isolated group for the sandboxed user, so that we can keep its access rights more restricted.

setup_group() {
    if dscl . -read /Groups/"$CLAUDE_GROUP" >/dev/null 2>&1; then
        echo "  Group $CLAUDE_GROUP already exists"
    else
        echo "  Creating group: $CLAUDE_GROUP"
        dseditgroup -o create "$CLAUDE_GROUP"
        echo "  Group created"
    fi
    echo ""
}

remove_group() {
    if dscl . -read /Groups/"$CLAUDE_GROUP" >/dev/null 2>&1; then
        dseditgroup -o delete "$CLAUDE_GROUP"
        echo "  Group removed"
    else
        echo "  Group $CLAUDE_GROUP does not exist"
    fi
    echo ""
}
