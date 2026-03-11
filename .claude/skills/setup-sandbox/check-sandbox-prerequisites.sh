#!/usr/bin/env bash

# Claude Code Native Sandbox Prerequisites Check
# Cross-platform: macOS (Seatbelt) and Linux (bubblewrap + socat)
# Exit code 0 = prerequisites met, 1 = not met

# Silent mode support (matches verify-sandbox.sh pattern)
if [ "$1" = "--silent" ] || [ "$1" = "-q" ]; then
    SILENT=true
else
    SILENT=false
fi

PREREQS_MET=true
PLATFORM="$(uname -s)"

# ─── macOS ───────────────────────────────────────────────────────────────────

if [ "$PLATFORM" = "Darwin" ]; then
    # macOS uses Seatbelt (built-in) — no installation required
    if command -v sandbox-exec >/dev/null 2>&1; then
        [ "$SILENT" = false ] && echo "OK: macOS detected — Seatbelt sandbox available (built-in)"
    else
        [ "$SILENT" = false ] && echo "WARN: macOS detected but sandbox-exec not found (unexpected)"
        PREREQS_MET=false
    fi

# ─── Linux / WSL ─────────────────────────────────────────────────────────────

elif [ "$PLATFORM" = "Linux" ]; then

    # Check 1: Is bwrap installed?
    if command -v bwrap >/dev/null 2>&1; then
        BWRAP_VERSION=$(bwrap --version 2>&1 | head -1)
        [ "$SILENT" = false ] && echo "OK: bubblewrap installed ($BWRAP_VERSION)"
    else
        [ "$SILENT" = false ] && echo "FAIL: bubblewrap (bwrap) not installed"
        [ "$SILENT" = false ] && echo "  Fix: sudo apt-get install bubblewrap"
        PREREQS_MET=false
    fi

    # Check 2: Is socat installed? (required for network proxy)
    if command -v socat >/dev/null 2>&1; then
        [ "$SILENT" = false ] && echo "OK: socat installed"
    else
        [ "$SILENT" = false ] && echo "FAIL: socat not installed (required for network isolation)"
        [ "$SILENT" = false ] && echo "  Fix: sudo apt-get install socat"
        PREREQS_MET=false
    fi

    # Check 3: AppArmor restrict_unprivileged_userns
    # Only relevant on kernels that have this sysctl (Ubuntu 23.10+)
    SYSCTL_KEY="kernel.apparmor_restrict_unprivileged_userns"
    if [ -f "/proc/sys/kernel/apparmor_restrict_unprivileged_userns" ]; then
        USERNS_VALUE=$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2>/dev/null)
        if [ "$USERNS_VALUE" = "0" ]; then
            [ "$SILENT" = false ] && echo "OK: $SYSCTL_KEY = 0 (unrestricted)"
        else
            # Check if bwrap has an AppArmor unconfine override
            if [ -L "/etc/apparmor.d/disable/usr.bin.bwrap" ]; then
                [ "$SILENT" = false ] && echo "OK: $SYSCTL_KEY = $USERNS_VALUE but bwrap is unconfined via AppArmor"
            else
                [ "$SILENT" = false ] && echo "WARN: $SYSCTL_KEY = $USERNS_VALUE (may block bwrap)"
                [ "$SILENT" = false ] && echo "  Fix: sudo sysctl -w $SYSCTL_KEY=0"
                [ "$SILENT" = false ] && echo "  Persist: echo '$SYSCTL_KEY=0' | sudo tee /etc/sysctl.d/99-bwrap.conf"
                PREREQS_MET=false
            fi
        fi
    else
        [ "$SILENT" = false ] && echo "OK: AppArmor user namespace restriction not present (no action needed)"
    fi

    # Check 4: Is @anthropic-ai/sandbox-runtime installed? (seccomp filter)
    # Source nvm if needed (npm may only be available via nvm)
    if ! command -v npm >/dev/null 2>&1; then
        for _nvm_dir in "${NVM_DIR:-}" "$HOME/.nvm" "$HOME/.config/nvm"; do
            if [ -n "$_nvm_dir" ] && [ -s "$_nvm_dir/nvm.sh" ]; then
                export NVM_DIR="$_nvm_dir"
                . "$_nvm_dir/nvm.sh"
                break
            fi
        done
    fi
    if command -v npm >/dev/null 2>&1 && npm list -g @anthropic-ai/sandbox-runtime >/dev/null 2>&1; then
        [ "$SILENT" = false ] && echo "OK: @anthropic-ai/sandbox-runtime installed (seccomp filter)"
    else
        [ "$SILENT" = false ] && echo "FAIL: @anthropic-ai/sandbox-runtime not installed (required for seccomp filter)"
        [ "$SILENT" = false ] && echo "  Fix: npm install -g @anthropic-ai/sandbox-runtime"
        PREREQS_MET=false
    fi

    # Check 5: Functional test — can bwrap actually create a user namespace?
    if command -v bwrap >/dev/null 2>&1; then
        if timeout 5 bwrap --ro-bind / / --dev /dev --proc /proc -- /bin/true 2>/dev/null; then
            [ "$SILENT" = false ] && echo "OK: bwrap functional test passed (user namespaces work)"
        else
            [ "$SILENT" = false ] && echo "FAIL: bwrap cannot create user namespaces"
            [ "$SILENT" = false ] && echo "  This may be caused by AppArmor, seccomp, or kernel configuration"
            PREREQS_MET=false
        fi
    fi

# ─── Unsupported platform ────────────────────────────────────────────────────

else
    [ "$SILENT" = false ] && echo "WARN: Unsupported platform ($PLATFORM) — sandbox may not work"
    PREREQS_MET=false
fi

# ─── Settings check (informational, does not affect exit code) ───────────────

SETTINGS_FILE=""
if [ -f ".claude/settings.local.json" ]; then
    SETTINGS_FILE=".claude/settings.local.json"
elif [ -f "$HOME/projects/dx-claude/.claude/settings.local.json" ]; then
    SETTINGS_FILE="$HOME/projects/dx-claude/.claude/settings.local.json"
fi

if [ -n "$SETTINGS_FILE" ] && command -v jq >/dev/null 2>&1; then
    SANDBOX_ENABLED=$(jq -r '.sandbox.enabled // empty' "$SETTINGS_FILE" 2>/dev/null)
    if [ "$SANDBOX_ENABLED" = "true" ]; then
        [ "$SILENT" = false ] && echo "INFO: Sandbox enabled in $SETTINGS_FILE"
    elif [ "$SANDBOX_ENABLED" = "false" ]; then
        [ "$SILENT" = false ] && echo "INFO: Sandbox disabled in $SETTINGS_FILE (enable with /sandbox)"
    fi
fi

# ─── Result ──────────────────────────────────────────────────────────────────

if [ "$PREREQS_MET" = true ]; then
    [ "$SILENT" = false ] && echo "" && echo "All native sandbox prerequisites met."
    exit 0
else
    [ "$SILENT" = false ] && echo "" && echo "Some prerequisites not met. See above for fixes."
    exit 1
fi
