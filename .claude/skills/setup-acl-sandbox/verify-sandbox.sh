#!/usr/bin/env bash

# Claude Code ACL Sandbox Verification Script
# Checks that the sandbox is correctly configured:
#   1. Gitconfig is a real file with safe.directory and user identity
#   2. Bidirectional ACLs are present on configured directories
#   3. Git operations work as claude-code in repos
#
# Usage:
#   ./verify-sandbox.sh          # Verbose output
#   ./verify-sandbox.sh --silent  # Exit code only (0=pass, 1=fail)

CLAUDE_USER="claude-code"
CLAUDE_GROUP="claude-code"
MAIN_USER="${SUDO_USER:-$USER}"
CONF_FILE="./claude-permissions.conf"
SILENT=false
ERRORS=0

if [[ "$1" == "--silent" ]]; then
    SILENT=true
fi

log() {
    if [ "$SILENT" = false ]; then
        echo "$@"
    fi
}

pass() {
    log "  ✓ $1"
}

fail() {
    log "  ❌ $1"
    ERRORS=$((ERRORS + 1))
}

warn() {
    log "  ⚠️  $1"
}

log "=================================================="
log "Claude Code ACL Sandbox Verification"
log "=================================================="
log ""

# Detect main user if not running as root
if [ "$EUID" -eq 0 ]; then
    MAIN_USER="${SUDO_USER:-$USER}"
else
    # If not root, try to figure out the main user from the config file paths
    if [ -f "$CONF_FILE" ]; then
        MAIN_USER=$(grep -v '^#' "$CONF_FILE" | grep -v '^[[:space:]]*$' | head -1 | grep -oP '/home/\K[^/]+' || echo "$USER")
    else
        MAIN_USER="$USER"
    fi
fi

log "Main user: $MAIN_USER"
log "Claude user: $CLAUDE_USER"
log ""

# ─── Check 1: User and group exist ───

log "Check 1: User and group"
log "-----------------------"

if id "$CLAUDE_USER" &>/dev/null; then
    pass "User $CLAUDE_USER exists"
else
    fail "User $CLAUDE_USER does not exist"
fi

if getent group "$CLAUDE_GROUP" >/dev/null 2>&1; then
    pass "Group $CLAUDE_GROUP exists"
else
    fail "Group $CLAUDE_GROUP does not exist"
fi

if groups "$MAIN_USER" 2>/dev/null | grep -q "$CLAUDE_GROUP"; then
    pass "$MAIN_USER is member of $CLAUDE_GROUP"
else
    fail "$MAIN_USER is NOT member of $CLAUDE_GROUP (run setup or log out/in)"
fi

log ""

# ─── Check 2: Gitconfig ───

log "Check 2: Git configuration"
log "--------------------------"

CLAUDE_GITCONFIG="/home/$CLAUDE_USER/.gitconfig"

if [ -L "$CLAUDE_GITCONFIG" ]; then
    fail ".gitconfig is a symlink (should be a real file)"
    warn "Symlink target: $(readlink "$CLAUDE_GITCONFIG")"
elif [ -f "$CLAUDE_GITCONFIG" ]; then
    pass ".gitconfig is a real file"

    # Check safe.directory
    if grep -q 'directory = \*' "$CLAUDE_GITCONFIG" 2>/dev/null; then
        pass "safe.directory = * is set"
    else
        fail "safe.directory = * is NOT set (git will report dubious ownership)"
    fi

    # Check user.name
    if grep -q '\[user\]' "$CLAUDE_GITCONFIG" 2>/dev/null && grep -q 'name = ' "$CLAUDE_GITCONFIG" 2>/dev/null; then
        USER_NAME=$(grep 'name = ' "$CLAUDE_GITCONFIG" | head -1 | sed 's/.*name = //')
        pass "user.name is set: $USER_NAME"
    else
        warn "user.name is not set (commits may fail)"
    fi

    # Check user.email
    if grep -q 'email = ' "$CLAUDE_GITCONFIG" 2>/dev/null; then
        USER_EMAIL=$(grep 'email = ' "$CLAUDE_GITCONFIG" | head -1 | sed 's/.*email = //')
        pass "user.email is set: $USER_EMAIL"
    else
        warn "user.email is not set (commits may fail)"
    fi

    # Check ownership
    GITCONFIG_OWNER=$(stat -c '%U:%G' "$CLAUDE_GITCONFIG")
    if [ "$GITCONFIG_OWNER" = "$CLAUDE_USER:$CLAUDE_GROUP" ]; then
        pass "Owned by $CLAUDE_USER:$CLAUDE_GROUP"
    else
        fail "Owned by $GITCONFIG_OWNER (expected $CLAUDE_USER:$CLAUDE_GROUP)"
    fi
else
    fail ".gitconfig does not exist at $CLAUDE_GITCONFIG"
fi

log ""

# ─── Check 2.5: gh CLI access ───

log "Check 2.5: gh CLI access"
log "------------------------"

GH_CONFIG_DIR="/home/$MAIN_USER/.config/gh"
CLAUDE_GH_SYMLINK="/home/$CLAUDE_USER/.config/gh"

if [ ! -d "$GH_CONFIG_DIR" ]; then
    warn "gh CLI config not found at $GH_CONFIG_DIR (run 'gh auth login' first)"
else
    # Check ACL on directory
    if getfacl "$GH_CONFIG_DIR" 2>/dev/null | grep -q "user:${CLAUDE_USER}:r-x"; then
        pass "ACL r-x on $GH_CONFIG_DIR"
    else
        fail "ACL r-x NOT set on $GH_CONFIG_DIR (claude-code cannot enter gh config dir)"
    fi

    # Check ACL on hosts.yml
    if [ -f "$GH_CONFIG_DIR/hosts.yml" ]; then
        if getfacl "$GH_CONFIG_DIR/hosts.yml" 2>/dev/null | grep -q "user:${CLAUDE_USER}:r--"; then
            pass "ACL r-- on hosts.yml"
        else
            fail "ACL r-- NOT set on hosts.yml (claude-code cannot read gh token)"
        fi
    else
        warn "hosts.yml not found — gh auth login may not have been run"
    fi

    # Check symlink
    if [ -L "$CLAUDE_GH_SYMLINK" ]; then
        SYMLINK_TARGET=$(readlink "$CLAUDE_GH_SYMLINK")
        if [ "$SYMLINK_TARGET" = "$GH_CONFIG_DIR" ]; then
            pass "Symlink $CLAUDE_GH_SYMLINK -> $GH_CONFIG_DIR"
        else
            fail "Symlink $CLAUDE_GH_SYMLINK points to wrong target: $SYMLINK_TARGET (expected $GH_CONFIG_DIR)"
        fi
    else
        fail "Symlink $CLAUDE_GH_SYMLINK does not exist"
    fi
fi

log ""

# ─── Check 3: Bidirectional ACLs ───

log "Check 3: Bidirectional ACLs"
log "----------------------------"

if [ ! -f "$CONF_FILE" ]; then
    warn "Config file not found: $CONF_FILE (skipping ACL checks)"
else
    first_dir=$(grep -v '^#' "$CONF_FILE" | grep -v '^[[:space:]]*$' | head -1 | xargs)

    if [ -z "$first_dir" ]; then
        warn "No directories in config file"
    elif [ ! -d "$first_dir" ]; then
        fail "First configured directory does not exist: $first_dir"
    else
        log "  Checking: $first_dir"
        ACL_OUTPUT=$(getfacl "$first_dir" 2>/dev/null)

        # Check claude-code user ACL
        if echo "$ACL_OUTPUT" | grep -q "^user:${CLAUDE_USER}:rwx"; then
            pass "user:${CLAUDE_USER}:rwx present"
        else
            fail "user:${CLAUDE_USER}:rwx NOT present"
        fi

        # Check default claude-code user ACL
        if echo "$ACL_OUTPUT" | grep -q "^default:user:${CLAUDE_USER}:rwx"; then
            pass "default:user:${CLAUDE_USER}:rwx present"
        else
            fail "default:user:${CLAUDE_USER}:rwx NOT present"
        fi

        # Check main user ACL (bidirectional)
        if echo "$ACL_OUTPUT" | grep -q "^user:${MAIN_USER}:rwx"; then
            pass "user:${MAIN_USER}:rwx present (bidirectional)"
        else
            fail "user:${MAIN_USER}:rwx NOT present (files by $CLAUDE_USER won't be editable by $MAIN_USER)"
        fi

        # Check default main user ACL (bidirectional)
        if echo "$ACL_OUTPUT" | grep -q "^default:user:${MAIN_USER}:rwx"; then
            pass "default:user:${MAIN_USER}:rwx present (bidirectional)"
        else
            fail "default:user:${MAIN_USER}:rwx NOT present (new files by $CLAUDE_USER won't inherit $MAIN_USER access)"
        fi

        # Check group ACL
        if echo "$ACL_OUTPUT" | grep -q "^group:${CLAUDE_GROUP}:rwx"; then
            pass "group:${CLAUDE_GROUP}:rwx present"
        else
            warn "group:${CLAUDE_GROUP}:rwx not present (optional but recommended)"
        fi

        # Check default group ACL
        if echo "$ACL_OUTPUT" | grep -q "^default:group:${CLAUDE_GROUP}:rwx"; then
            pass "default:group:${CLAUDE_GROUP}:rwx present"
        else
            warn "default:group:${CLAUDE_GROUP}:rwx not present (optional but recommended)"
        fi

        # WSL2-specific: check other::rwx (needed for 9P / Windows IDEs)
        if grep -qi 'microsoft\|wsl' /proc/version 2>/dev/null; then
            log ""
            log "  WSL2 detected — checking other::rwx (needed for 9P / Windows IDEs)"
            if echo "$ACL_OUTPUT" | grep -q "^other::rwx"; then
                pass "other::rwx present (Windows IDEs can write files)"
            else
                fail "other::rwx NOT present (files may appear read-only in PHPStorm/Windows)"
            fi
            if echo "$ACL_OUTPUT" | grep -q "^default:other::rwx"; then
                pass "default:other::rwx present (new files inherit)"
            else
                fail "default:other::rwx NOT present (new files may appear read-only)"
            fi
        fi
    fi
fi

log ""

# ─── Check 4: Git works as claude-code ───

log "Check 4: Git operations as $CLAUDE_USER"
log "----------------------------------------"

if [ ! -f "$CONF_FILE" ]; then
    warn "Config file not found, skipping git check"
else
    # Find a git repo in configured directories
    first_dir=$(grep -v '^#' "$CONF_FILE" | grep -v '^[[:space:]]*$' | head -1 | xargs)
    GIT_REPO=""

    if [ -d "$first_dir/.git" ]; then
        GIT_REPO="$first_dir"
    else
        # Look for repos subdirectory
        if [ -d "$first_dir/repos" ]; then
            for repo_dir in "$first_dir/repos"/*/; do
                if [ -d "${repo_dir}.git" ]; then
                    GIT_REPO="${repo_dir%/}"
                    break
                fi
            done
        fi
    fi

    if [ -n "$GIT_REPO" ]; then
        log "  Testing git in: $GIT_REPO"

        # Try running git status as claude-code
        if [ "$EUID" -eq 0 ]; then
            GIT_OUTPUT=$(sudo -u "$CLAUDE_USER" git -C "$GIT_REPO" status --porcelain 2>&1) && GIT_RC=0 || GIT_RC=$?
        else
            GIT_OUTPUT=$(git -C "$GIT_REPO" status --porcelain 2>&1) && GIT_RC=0 || GIT_RC=$?
        fi

        if [ $GIT_RC -eq 0 ]; then
            pass "git status works in $GIT_REPO"
        else
            if echo "$GIT_OUTPUT" | grep -q "dubious ownership"; then
                fail "Git reports 'dubious ownership' — safe.directory not set correctly"
            else
                fail "git status failed: $GIT_OUTPUT"
            fi
        fi
    else
        warn "No git repository found in configured directories"
    fi
fi

log ""

# ─── Summary ───

log "=================================================="
if [ $ERRORS -eq 0 ]; then
    log "✅ All checks passed!"
    log "=================================================="
    exit 0
else
    log "❌ $ERRORS check(s) failed"
    log "=================================================="
    log ""
    log "To fix issues, run:"
    log "  cd $(dirname "$0") && sudo -E ./setup-sandbox.sh"
    exit 1
fi
