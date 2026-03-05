#!/usr/bin/env bash
set -e

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/bootstrap.sh"

log_header "Claude Code ACL Sandbox Setup (macOS)"

log_step 1 "Creating $CLAUDE_GROUP group"
setup_group

log_step 2 "Creating $CLAUDE_USER user"
setup_user

log_step 3 "Adding $MAIN_USER to $CLAUDE_GROUP group"
setup_group_membership

log_step 4 "Parsing ACL configuration"
parse_acl_config

log_step 5 "Applying traverse ACLs to parent directories"
setup_traverse_acls

log_step 6 "Applying ACLs to target paths"
setup_path_acls

log_step 7 "Configuring passwordless sudo"
setup_passwordless_sudo

log_step 8 "Configuring AWS credential proxy"
setup_aws_credential_proxy

log_step 9 "Installing chown hook"
setup_chown_hook

log_header "Setup Complete!"

echo "Next steps:"
echo ""
echo "1. Log out and back in (required for group membership)"
echo ""
echo "2. Run Claude Code:"
echo "   ./start-claude.sh"
