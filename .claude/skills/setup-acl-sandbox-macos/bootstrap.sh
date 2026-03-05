#!/usr/bin/env bash

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "$SKILL_DIR/../../../scripts" && pwd)"

source "$SKILL_DIR/lib/common.sh"
source "$SKILL_DIR/lib/group.sh"
source "$SKILL_DIR/lib/user.sh"
source "$SKILL_DIR/lib/group-membership.sh"
source "$SKILL_DIR/lib/acl-config.sh"
source "$SKILL_DIR/lib/acl-traverse.sh"
source "$SKILL_DIR/lib/acl-paths.sh"
source "$SKILL_DIR/lib/passwordless-sudo.sh"
source "$SKILL_DIR/lib/aws-credential-proxy.sh"
source "$SKILL_DIR/lib/chown-hook.sh"

require_macos
require_root
