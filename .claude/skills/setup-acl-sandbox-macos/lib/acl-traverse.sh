#!/usr/bin/env bash

# Recursively discovers all the parents of all the whitelisted files/folders.
# Sets the minimum necessary rights on those folders that don't already have them.
# These enable traversal only - they are needed so that Claude can `cd` into the paths it can access.

TRAVERSE_ACE="$CLAUDE_USER allow execute,readattr,search"

_gather_parent_directories() {
    local paths_list=""
    for p in "${ACL_PATHS[@]}"; do
        paths_list+="$p"$'\n'
    done

    declare -A seen
    for entry in "${ACL_PATHS[@]}"; do
        local parent
        parent=$(dirname "$entry")
        while [ "$parent" != "/" ] && [ "$parent" != "." ]; do
            if echo "$paths_list" | grep -qxF "$parent"; then
                parent=$(dirname "$parent")
                continue
            fi
            if [ -z "${seen[$parent]+x}" ]; then
                seen["$parent"]=1
                echo "$parent"
            fi
            parent=$(dirname "$parent")
        done
    done
}

setup_traverse_acls() {
    local applied=false
    while IFS= read -r parent_dir; do
        # Skip if world-traversable (other has execute bit)
        local mode other
        mode=$(stat -f '%p' "$parent_dir" 2>/dev/null || echo "0")
        other=$((mode & 07))
        [ $((other & 1)) -ne 0 ] && continue

        # Skip if claude-code ACL already present
        if /bin/ls -led "$parent_dir" 2>/dev/null | grep -q "$CLAUDE_USER"; then
            echo "  Already has ACL: $parent_dir (skipping)"
            continue
        fi

        echo "  Adding traverse ACL: $parent_dir"
        if chmod +a "$TRAVERSE_ACE" "$parent_dir" 2>&1; then
            echo "    Traverse ACL applied"
        else
            echo "    Failed to add traverse ACL"
        fi
        applied=true
    done < <(_gather_parent_directories)

    if [ "$applied" = false ]; then
        echo "  No parent directories need traverse ACLs (all world-traversable)"
    fi
    echo ""
}

remove_traverse_acls() {
    local removed=false
    while IFS= read -r parent_dir; do
        if /bin/ls -led "$parent_dir" 2>/dev/null | grep -q "$CLAUDE_USER"; then
            echo "  Removing traverse ACL from: $parent_dir"
            chmod -a "$TRAVERSE_ACE" "$parent_dir" 2>/dev/null || true
            removed=true
        fi
    done < <(_gather_parent_directories)

    if [ "$removed" = false ]; then
        echo "  No parent directories with traverse ACLs found"
    fi
    echo ""
}
