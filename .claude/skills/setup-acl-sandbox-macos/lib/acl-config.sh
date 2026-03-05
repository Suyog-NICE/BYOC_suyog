#!/usr/bin/env bash

# Parses and validates the claude-permissions.conf file.
# Loads the whitelisted paths into the ACL_PATHS array.

parse_acl_config() {
    local config_file="$SKILL_DIR/claude-permissions.conf"

    if [ ! -f "$config_file" ]; then
        echo "Configuration file not found: $config_file"
        echo ""
        echo "Please create it first:"
        echo "  cp claude-permissions.conf.dist claude-permissions.conf"
        echo "  nano claude-permissions.conf  # Edit USERNAME and paths"
        return 1
    fi

    if grep -q "/Users/USERNAME/" "$config_file"; then
        echo "Configuration still contains 'USERNAME' placeholder"
        echo ""
        echo "Please edit $config_file and replace USERNAME with your actual username"
        echo "  Your username: $MAIN_USER"
        return 1
    fi

    echo "Configuration: $config_file"
    echo ""

    # Read non-comment, non-empty lines
    local raw_paths
    raw_paths=$(grep -v '^#' "$config_file" | grep -v '^[[:space:]]*$' || true)

    if [ -z "$raw_paths" ]; then
        echo "No paths found in $config_file"
        return 1
    fi

    # Validate all paths exist
    ACL_PATHS=()

    local all_exist=true
    while IFS= read -r entry; do
        entry=$(echo "$entry" | xargs)
        if [ -e "$entry" ]; then
            ACL_PATHS+=("$entry")
            echo "  $entry"
        else
            echo "  MISSING: $entry"
            all_exist=false
        fi
    done <<< "$raw_paths"

    if [ "$all_exist" = false ]; then
        echo ""
        echo "Some paths don't exist. Please:"
        echo "  1. Update claude-permissions.conf to point to correct path on your filesystem"
        echo "  2. Run this script again"
        return 1
    fi

    echo ""
}
