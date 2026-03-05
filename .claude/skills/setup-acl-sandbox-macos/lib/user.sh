#!/usr/bin/env bash

# Creates the sandboxed user account that is hidden from the login screen.

setup_user() {
    if id "$CLAUDE_USER" &>/dev/null; then
        echo "  User $CLAUDE_USER already exists"
    else
        # Find the next available UID below 500 (hidden/system range on macOS)
        NEXT_UID=499
        while dscl . -list /Users UniqueID | awk '{print $2}' | grep -qx "$NEXT_UID"; do
            NEXT_UID=$((NEXT_UID - 1))
            if [ "$NEXT_UID" -lt 200 ]; then
                echo "  Could not find a free UID in the 200-499 range"
                exit 1
            fi
        done
        echo "  Using UID: $NEXT_UID"

        GROUP_GID=$(dscl . -read /Groups/"$CLAUDE_GROUP" PrimaryGroupID | awk '{print $2}')

        echo "  Creating user via Directory Services..."
        dscl . -create /Users/"$CLAUDE_USER"
        dscl . -create /Users/"$CLAUDE_USER" UniqueID "$NEXT_UID"
        dscl . -create /Users/"$CLAUDE_USER" PrimaryGroupID "$GROUP_GID"
        dscl . -create /Users/"$CLAUDE_USER" UserShell /bin/zsh
        dscl . -create /Users/"$CLAUDE_USER" NFSHomeDirectory /Users/"$CLAUDE_USER"
        dscl . -create /Users/"$CLAUDE_USER" RealName "Claude Code Sandbox"

        dscl . -create /Users/"$CLAUDE_USER" IsHidden 1

        echo "  User created (hidden, UID $NEXT_UID)"
    fi
    echo ""
}

remove_user() {
    if id "$CLAUDE_USER" &>/dev/null; then
        sysadminctl -deleteUser "$CLAUDE_USER"
        echo "  User removed"
    else
        echo "  User $CLAUDE_USER does not exist"
    fi
    echo ""
}
