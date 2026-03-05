#!/usr/bin/env bash
set -e

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/bootstrap.sh"

log_header "Claude Code ACL Sandbox Removal (macOS)"

log_step 1 "Removing ACL permissions"
parse_acl_config
remove_path_acls
remove_traverse_acls

log_step 2 "Removing passwordless sudo"
remove_passwordless_sudo

log_step 3 "Removing AWS credential proxy"
remove_aws_credential_proxy

log_step 4 "Removing chown hook"
remove_chown_hook

log_step 5 "Removing group membership"
remove_group_membership

log_step 6 "Removing $CLAUDE_USER user"
remove_user

log_step 7 "Removing $CLAUDE_GROUP group"
remove_group

log_header "Cleanup Complete!"

echo "Next steps:"
echo "  - Restart computer (not restarting can lead to your terminal being unresponsive)"
echo ""
