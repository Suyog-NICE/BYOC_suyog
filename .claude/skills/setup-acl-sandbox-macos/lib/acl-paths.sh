#!/usr/bin/env bash

# This is the heart of the sandboxing mechanism.
# Grants Claude access to whitelisted files and folders, locking it out of the rest of the filesystem.

DIR_ACE="$CLAUDE_USER allow read,write,execute,delete,append,readattr,writeattr,readextattr,writeextattr,list,search,add_file,add_subdirectory,delete_child,file_inherit,directory_inherit"
FILE_ACE="$CLAUDE_USER allow read,write,execute,delete,append,readattr,writeattr,readextattr,writeextattr"

setup_path_acls() {
    local failed=false
    for entry in "${ACL_PATHS[@]}"; do
        if [ -d "$entry" ]; then
            if chmod -R +a "$DIR_ACE" "$entry" 2>&1; then
                echo "    ACLs applied (folder $entry)"
            else
                echo "    Failed to apply ACLs (folder $entry)"
                failed=true
            fi
        else
            if chmod +a "$FILE_ACE" "$entry" 2>&1; then
                echo "    ACL applied (file $entry)"
            else
                echo "    Failed to apply ACL (file $entry)"
                failed=true
            fi
        fi
    done

    if [ "$failed" = true ]; then
        echo ""
        echo "Some ACLs failed to apply"
        return 1
    fi
    echo ""
}

remove_path_acls() {
    for entry in "${ACL_PATHS[@]}"; do
        if [ -d "$entry" ]; then
            chmod -R -a "$DIR_ACE" "$entry" 2>/dev/null || true
            echo "  $entry (directory)"
        else
            chmod -a "$FILE_ACE" "$entry" 2>/dev/null || true
            echo "  $entry (file)"
        fi
    done
    echo ""
}
