#!/usr/bin/env bash
set -euo pipefail

# AWS Credential Proxy for Claude Code ACL Sandbox
#
# This script bridges the gap between the claude-code user (which cannot
# access the credential backend) and the main user (who can).
#
# When run as the main user: executes aws-vault directly
# When run as claude-code: re-invokes itself via sudo as the main user
#
# Works on both Linux (secret-service/gnome-keyring) and macOS (Keychain).
#
# SECURITY NOTE: The sudoers entry allows claude-code to run this specific
# script as the main user. Because this script lives in a directory writable
# by claude-code (via ACLs), a compromised claude-code could modify it to
# run arbitrary commands as the main user. For hardened setups, install a
# root-owned copy to /usr/local/bin/ and point the sudoers entry there.
#
# Sudoers setup: sudo ./skills/setup-acl-sandbox/setup-aws-credential-proxy.sh
# Usage: /path/to/get-aws-credentials.sh [profile]

# --- Configuration ---
# Auto-detect the main user from the repo directory owner (works for any developer)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
MAIN_USER="$(stat -c '%U' "$REPO_ROOT" 2>/dev/null || stat -f '%Su' "$REPO_ROOT" 2>/dev/null)"
DEFAULT_PROFILE="${AWS_DEFAULT_PROFILE:-be-eu1}"

if [[ -z "$MAIN_USER" ]]; then
    echo "ERROR: Could not determine repo owner from $REPO_ROOT" >&2
    exit 1
fi

# --- Input validation ---
PROFILE="${1:-$DEFAULT_PROFILE}"

# Strict validation: profile name must be alphanumeric, hyphens, underscores only
# This prevents command injection through the profile argument
if [[ ! "$PROFILE" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    echo "ERROR: Invalid profile name: '$PROFILE'" >&2
    echo "Profile names may only contain letters, numbers, hyphens, and underscores." >&2
    exit 1
fi

# --- User context detection ---
CURRENT_USER="$(id -un)"

if [ "$CURRENT_USER" != "$MAIN_USER" ]; then
    # Resolve to absolute path so sudo can match against the sudoers entry
    SCRIPT_PATH="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
    # Running as claude-code (or any non-main user) -- re-invoke as main user
    exec sudo -u "$MAIN_USER" "$SCRIPT_PATH" "$PROFILE"
fi

# --- Running as main user: fetch credentials ---

# Run aws-vault and extract only session credentials via jq
aws-vault exec "$PROFILE" --json \
    | jq '{Credentials:{AccessKeyId:.AccessKeyId, SecretAccessKey:.SecretAccessKey, SessionToken:.SessionToken}}'
