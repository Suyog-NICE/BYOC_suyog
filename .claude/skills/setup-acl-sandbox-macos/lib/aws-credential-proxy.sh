#!/usr/bin/env bash

# Allows the sandboxed user to ask for AWS credentials via your user.
# It asks your user to run a script designed specifically to obtain AWS credentials via aws-vault,
# without Claude having direct access to your Keychain.

AWS_SUDOERS_FILE="/etc/sudoers.d/claude-code-aws-credentials"

setup_aws_credential_proxy() {
    echo "Checking prerequisites..."
    echo ""

    if ! command -v aws-vault &>/dev/null; then
        echo "aws-vault not found in PATH"
        echo "  Install: brew install aws-vault"
        return 1
    fi
    echo "  aws-vault found at $(which aws-vault)"

    if ! command -v jq &>/dev/null; then
        echo "jq not found in PATH"
        echo "  Install: brew install jq"
        return 1
    fi
    echo "  jq found at $(which jq)"

    local DEFAULT_PROFILE="${AWS_DEFAULT_PROFILE:-be-eu1}"
    echo "  Default AWS profile: $DEFAULT_PROFILE"
    echo ""

    echo "Verifying credential proxy script"
    echo "----------------------------------"

    local CREDENTIAL_SCRIPT="$SCRIPTS_DIR/get-aws-credentials.sh"

    if [ ! -f "$CREDENTIAL_SCRIPT" ]; then
        echo "Script not found: $CREDENTIAL_SCRIPT"
        return 1
    fi

    echo "Configuring sudoers entry"
    echo "-------------------------"

    if [ -f "$AWS_SUDOERS_FILE" ]; then
        echo "  Sudoers already configured: $AWS_SUDOERS_FILE (skipping)"
    else
        cat > /tmp/claude-code-aws-sudoers <<EOF
# Allow claude-code to run AWS credential proxy as $MAIN_USER
# This enables claude-code to obtain temporary AWS session credentials
# via aws-vault (macOS Keychain backend) without direct Keychain access
$CLAUDE_USER ALL=($MAIN_USER) NOPASSWD: $CREDENTIAL_SCRIPT
EOF

        install -m 0440 /tmp/claude-code-aws-sudoers "$AWS_SUDOERS_FILE"
        rm -f /tmp/claude-code-aws-sudoers
        echo "  Sudoers file created: $AWS_SUDOERS_FILE"
    fi

    echo ""

    echo "Testing credential proxy"
    echo "------------------------"

    echo "  Testing as $MAIN_USER..."
    if sudo -u "$MAIN_USER" "$CREDENTIAL_SCRIPT" "$DEFAULT_PROFILE" >/dev/null 2>&1; then
        echo "    Works as $MAIN_USER"
    else
        echo "    Failed as $MAIN_USER (MFA may be needed, or session expired)"
        echo "    This is normal if MFA is required and no cached session exists"
    fi

    echo "  Testing as $CLAUDE_USER..."
    if sudo -u "$CLAUDE_USER" "$CREDENTIAL_SCRIPT" "$DEFAULT_PROFILE" >/dev/null 2>&1; then
        echo "    Works as $CLAUDE_USER (via sudo)"
    else
        echo "    Failed as $CLAUDE_USER"
        echo "    This may be normal if MFA is required"
        echo "    Run manually to test: sudo -u $CLAUDE_USER $CREDENTIAL_SCRIPT $DEFAULT_PROFILE"
    fi

    echo ""

    echo "Installed:"
    echo "  Script: $CREDENTIAL_SCRIPT"
    echo "  Sudoers: $AWS_SUDOERS_FILE"
    echo ""
    echo "Note: macOS uses Keychain as the aws-vault backend by default."
    echo "The claude-code user cannot access Keychain directly, which is why"
    echo "the proxy re-invokes aws-vault as $MAIN_USER who has Keychain access."
    echo ""
    echo "Usage:"
    echo "  $CREDENTIAL_SCRIPT                    # Uses default profile: $DEFAULT_PROFILE"
    echo "  $CREDENTIAL_SCRIPT some-other-profile # Specify profile"
    echo ""
    echo "For .claude/settings.json or .claude/settings.local.json:"
    echo "  \"awsCredentialExport\": \"$CREDENTIAL_SCRIPT $DEFAULT_PROFILE\""
    echo ""
}

remove_aws_credential_proxy() {
    if [ -f "$AWS_SUDOERS_FILE" ]; then
        rm -f "$AWS_SUDOERS_FILE"
        echo "  Removed: $AWS_SUDOERS_FILE"
    else
        echo "  Sudoers file not found: $AWS_SUDOERS_FILE (already removed)"
    fi
}
