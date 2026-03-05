---
name: "Setup ACL Sandbox (macOS)"
description: "Configure ACL-based sandbox for Claude Code to safely use --dangerously-skip-permissions on macOS"
when_to_use: "User wants to run Claude Code with filesystem restrictions using macOS ACLs"
allowed-tools: "*"
---

# Setup ACL Sandbox (macOS)

> **macOS only.** This skill relies on macOS-specific tools (`chmod +a`, `dscl`, `dseditgroup`, `sysadminctl`, macOS-style `stat -f`) and will not work on Linux. Linux uses a completely different ACL system (`setfacl`/`getfacl`) and different user management (`useradd`/`groupadd`). See the `setup-acl-sandbox` skill for the Linux version.

## Purpose

Create an OS-level security perimeter for Claude Code using macOS ACLs (Access Control Lists). This allows safe use of `--dangerously-skip-permissions` by restricting filesystem access through user isolation and ACL-based permissions.

## When to Use This Skill

- User is on **macOS** (not Linux)
- User wants to use `--dangerously-skip-permissions` safely
- User wants to restrict Claude Code to specific directories
- User wants to preserve original file ownership while granting access

## What This Does

Creates a `claude-code` system user with ACL-based access to only specified directories:

**Allowed (via ACL):**
- Directories you specify (e.g., `~/Projects/dx-claude`, `~/.claude`)
- Individual files you specify (e.g., `/var/run/docker.sock`)
- System binaries (already world-readable via Homebrew)

**Denied (default permissions):**
- Your home directory (macOS defaults to `750`, blocking other users)
- Other users' home directories
- System configuration files

**Key Benefits:**
- Your files stay owned by you (e.g., `peter:staff`), but `claude-code` user gets access via ACLs
- Restricted to only approved directories
- Hidden system user (doesn't appear on login screen)

## What About --dangerously-skip-permissions?

With the ACL sandbox in place, you can safely use `--dangerously-skip-permissions` because:

**OS-Level Enforcement:**
- Even if Claude bypasses its permission prompts, the `claude-code` user cannot access files outside ACL grants
- Your files stay owned by you
- System directories remain protected by Unix permissions

**Safe Usage:**
```bash
./start-claude.sh --dangerously-skip-permissions
```

**Permission Flag Comparison:**

| Flag | Effect |
|------|--------|
| `--dangerously-skip-permissions` | Immediately bypasses ALL permission prompts |
| `--permission-mode bypassPermissions` | Same as above (alternative syntax) |
| `--allow-dangerously-skip-permissions` | Enables option to bypass, but doesn't activate it immediately |

## Quick Start

### 1. Copy and Edit Configuration

```bash
cd skills/setup-acl-sandbox-macos

# Copy template
cp claude-permissions.conf.dist claude-permissions.conf

# Edit with your username and paths
nano claude-permissions.conf
```

Replace `USERNAME` with your actual username (e.g., `Jan.Novak`).

The configuration file lists directories and files (one per line) that `claude-code` should have access to. Comments and blank lines are ignored.

### 2. Run Setup Script

```bash
sudo ./setup-sandbox.sh
```

The setup script will:
1. Create the `claude-code` user and group
2. Add you to the `claude-code` group
3. Apply ACLs to your specified directories
4. Verify ACL setup
5. Configure **passwordless sudo** — so you can run `sudo -u claude-code claude` without entering a password
6. Configure **AWS credential proxy** — so `claude-code` can obtain temporary AWS session credentials via aws-vault running as your user
7. Configure **chown hook** — so files edited by `claude-code` are automatically chowned back to you, preventing IDE lockout

### 3. Log Out and Back In

**Recommended** for group membership to activate.

### 4. Test It

```bash
# Switch to claude-code user
sudo -u claude-code bash

# Test allowed access
touch ~/Projects/dx-claude/test-file  # Should work (if configured)
ls ~/.claude                          # Should work (if configured)

# Test denied access
ls /Users/$USER/Desktop               # Should fail
touch /etc/test                       # Should fail

exit
```

### 5. Use Claude Code

```bash
./start-claude.sh
```

## Removing the Sandbox

To completely revert the ACL setup:

```bash
cd skills/setup-acl-sandbox-macos

sudo ./remove-sandbox.sh
```

The removal script will:

1. **Remove ACLs** from all configured directories
2. **Remove passwordless sudo** configuration
3. **Remove AWS credential proxy** (sudoers entry)
4. **Remove chown hook** (wrapper script and sudoers entry)
5. **Remove you** from the `claude-code` group
6. **Remove the `claude-code` user** and home directory (via `sysadminctl -deleteUser`)
7. **Remove the `claude-code` group**

After removal, **restart computer** to deactivate group membership.

## Why This Works

1. **User Isolation** - `claude-code` is a separate hidden user with limited access
2. **ACL Permissions** - Only specified directories grant access, with inherited ACLs for new files
3. **Ownership Preserved** - Your files remain yours (e.g., `peter:staff`)
4. **Default Deny** - macOS home directory `750` blocks access by default; only explicit ACL grants allow it
5. **Traverse Control** - Parent directories get minimal traverse-only ACLs, not full access

This creates a secure perimeter where `--dangerously-skip-permissions` becomes much safer because the OS enforces restrictions, not just Claude Code.
