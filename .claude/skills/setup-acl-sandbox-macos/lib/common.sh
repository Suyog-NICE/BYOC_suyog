#!/usr/bin/env bash

# --- Constants ---
CLAUDE_USER="claude-code"
CLAUDE_GROUP="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"

# --- Guard functions ---
require_macos() {
    if [[ "$(uname -s)" != "Darwin" ]]; then
        echo "This script is macOS-only and cannot run on $(uname -s)."
        echo "See the setup-acl-sandbox skill for the Linux version."
        exit 1
    fi
}

require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        echo "This script must be run with sudo"
        echo "  Usage: sudo $0"
        exit 1
    fi
}

require_main_user() {
    if [ "$MAIN_USER" = "root" ]; then
        echo "Cannot determine the real user (SUDO_USER not set)"
        echo "  Run with: sudo $0"
        exit 1
    fi
}

# --- Helpers ---
log_header() {
    local title="$1"
    echo "=================================================="
    echo "$title"
    echo "=================================================="
    echo ""
}

log_step() {
    local step="$1"
    local title="$2"
    local width=${#title}
    echo "Step $step: $title"
    printf '%0.s-' $(seq 1 $((width + ${#step} + 8)))
    echo ""
}
