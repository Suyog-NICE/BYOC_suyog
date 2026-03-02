---
name: "Setup ACL Sandbox"
description: "Configure ACL-based sandbox for Claude Code to safely use --dangerously-skip-permissions"
when_to_use: "User wants to run Claude Code with filesystem restrictions using Linux ACLs"
allowed-tools: "*"
---

# Setup ACL Sandbox

> **Linux only.** This skill relies on Linux-specific tools (`setfacl`/`getfacl`, `useradd`/`groupadd`/`usermod`, `getent`, Linux-style `stat -c`) and will not work on macOS. macOS uses a completely different ACL system (`chmod +a`) and different user management (`dscl`, `sysadminctl`). A separate macOS-compatible skill will be introduced in the future.

## Purpose

Create an OS-level security perimeter for Claude Code using Linux ACLs (Access Control Lists). This allows safe use of `--dangerously-skip-permissions` by restricting filesystem access through user isolation and ACL-based permissions.

## When to Use This Skill

- User is on **Linux** (not macOS)
- User wants to use `--dangerously-skip-permissions` safely
- User wants to restrict Claude Code to specific directories
- User wants to preserve original file ownership while granting access

## What This Does

Creates a `claude-code` system user with ACL-based access to only specified directories:

**Allowed (via ACL):**
- Directories you specify (e.g., `~/projects/dx-claude`, `~/.claude`)
- System binaries (read-only: `/usr/bin`, `/lib`)
- Docker commands (user added to `docker` group)

**Denied (default permissions):**
- Root directories (`/root`, `/etc/shadow`, `/boot`)
- Other users' home directories
- System configuration files

**Key Benefits:**
- Your files stay owned by you (e.g., `1000:1000`), but `claude-code` user gets access via ACLs
- Can run Docker containers for development work
- Restricted to only approved directories

## What About --dangerously-skip-permissions?

With the ACL sandbox in place, you can safely use `--dangerously-skip-permissions` because:

**OS-Level Enforcement:**
- Even if Claude bypasses its permission prompts, the `claude-code` user cannot access files outside ACL grants
- Your files stay owned by you (`1000:1000`)
- System directories remain protected by Unix permissions

**Recommended Usage:**
```bash
# Using the start script (recommended)
./start-claude.sh --dangerously-skip-permissions

# Or manually
sudo -u claude-code claude --dangerously-skip-permissions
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
cd skills/setup-acl-sandbox

# Copy template
cp claude-permissions.conf.dist claude-permissions.conf

# Edit with your username and paths
nano claude-permissions.conf
```

> **Note (Claude Code sandbox users):** If the native sandbox is enabled, the `cp` command above will fail with a "Read-only file system" error because `.claude/skills/` is outside the sandbox write allowlist. Use `dangerouslyDisableSandbox: true` for this step. If that is not available, ask the user to run the `cp` command manually in a terminal outside of Claude Code.

Replace `USERNAME` with your actual username (e.g., `jiri-bok`).

The configuration file lists directories (one per line) that `claude-code` should have access to. Comments and blank lines are ignored.

### 2. Run Setup Script

```bash
# Make executable
chmod +x setup-sandbox.sh

# Run with -E to preserve your environment variables (needed for AWS credential proxy)
sudo -E ./setup-sandbox.sh
```

The setup script will:
1. Create the `claude-code` user and group
2. Add you to the `claude-code` group
3. Apply ACLs to your specified directories
4. Verify ACL setup
5. **Configure Claude binary ACLs** — traverse permissions, recursive ACLs, default ACLs for version inheritance, and a system-wide symlink at `/usr/local/bin/claude`
6. Optionally configure **passwordless sudo** — so you can run `sudo -u claude-code claude` without entering a password
7. Optionally configure **AWS credential proxy** — so `claude-code` can obtain temporary AWS session credentials via aws-vault running as your user

### 3. Log Out and Back In

**Required** for group membership to activate.

### 4. Test It

```bash
# Switch to claude-code user
sudo -u claude-code bash

# Test allowed access
touch ~/projects/dx-claude/test-file  # Should work (if configured)
ls ~/.claude                          # Should work (if configured)
docker ps                             # Should work (if Docker installed)

# Test denied access
cat /etc/shadow                 # Should fail
touch /etc/test                 # Should fail

exit
```

### 5. Use Claude Code

```bash
# Using the start script (sets up tmux, auto-detects claude-code user)
./start-claude.sh

# Or manually
sudo -u claude-code claude

# Or with --dangerously-skip-permissions
sudo -u claude-code claude --dangerously-skip-permissions
```

## Configuration Files

The ACL setup uses two configuration files:

### claude-permissions.conf

Lists directories that `claude-code` should have access to (one per line):

```
# Main development workspace
/home/your-username/projects/dx-claude

# Claude Code configuration directory
/home/your-username/.claude
```

### claude-acl-entries.acl

Defines what permissions to grant (standard `setfacl -M` format):

```acl
# Grant read/write/execute access to existing files
user:claude-code:rwx

# Grant read/write/execute access to future files (default ACL)
default:user:claude-code:rwx
```

The setup script applies `claude-acl-entries.acl` recursively to each directory listed in `claude-permissions.conf`.

## Understanding ACLs

ACLs provide **additional permissions** beyond traditional Unix owner/group/other:

```
Your file: /home/you/projects/dx-claude/file.txt
Owner: you (1000:1000)           <- Ownership unchanged
Traditional permissions:
  Owner: rwx                     <- You have access
  Group: r-x
  Other: r-x

ACLs (extra layer):
  user:claude-code:rwx           <- claude-code ALSO has access
```

**Result:** Both you AND claude-code can access files, but ownership stays yours.

## Verification

```bash
# Check ownership unchanged
stat -c '%U:%G' ~/projects/dx-claude
# Output: your-username:your-username

# Check ACLs present
ls -la ~/projects/dx-claude
# Look for "+" in permissions: drwxr-xr-x+

# View ACL details
getfacl ~/projects/dx-claude
# Should show: user:claude-code:rwx
```

Use the quick verification script:

```bash
cd skills/setup-acl-sandbox

# Quick check
./verify-sandbox.sh

# Silent check (just exit code)
./verify-sandbox.sh --silent
echo $?  # 0 = active, 1 = not active
```

## Managing ACLs After Setup

### Adding More Directories Later

Edit `claude-permissions.conf` and add the directory path, then rerun:

```bash
cd skills/setup-acl-sandbox
sudo ./setup-sandbox.sh
```

Or apply manually:

```bash
sudo setfacl -R -M claude-acl-entries.acl /path/to/new/directory
```

### Reconfiguring Claude Binary ACLs

If you install Claude Code in a different location or need to fix permissions:

```bash
cd skills/setup-acl-sandbox
sudo ./setup-claude-binary-acls.sh
```

This script:
- Auto-detects the claude binary location
- Adds traverse permissions on all parent directories (`~/.local`, `~/.local/bin`, etc.)
- Adds recursive ACLs to the Claude installation directory
- Adds default ACLs so **future versions automatically inherit permissions**
- Creates a system-wide symlink at `/usr/local/bin/claude`

### How Default ACLs Work

Default ACLs ensure new files/directories automatically inherit permissions:

```bash
# View default ACLs
getfacl ~/.local/share/claude

# You should see:
# default:user:claude-code:r-x
```

When Claude updates to a new version, the new binary will automatically get `claude-code:r-x` permissions without any manual intervention.

## start-claude.sh

The `start-claude.sh` script in the repository root is the recommended way to launch Claude Code:

```bash
./start-claude.sh                              # Normal start
./start-claude.sh --dangerously-skip-permissions  # With permission bypass
./start-claude.sh my-session                   # Custom tmux session name
```

It automatically:
- Detects if the `claude-code` user exists and runs Claude as that user via `sudo`
- Prefers `/usr/local/bin/claude` (system symlink) to match the sudoers entry
- Sets up a tmux session for the Claude Code UI
- Falls back to running as your own user if the sandbox isn't set up

## Removing the Sandbox

To completely revert the ACL setup:

```bash
cd skills/setup-acl-sandbox

# Run removal script
sudo ./remove-sandbox.sh
```

The removal script will:

1. **Remove ACLs** from all configured directories
2. **Remove Claude binary ACLs** (including `/usr/local/bin/claude` symlink)
3. **Remove you** from the `claude-code` group
4. **Remove passwordless sudo** configuration
5. **Remove AWS credential proxy** (sudoers entry)
6. **Optionally remove** the `claude-code` user (you choose):
   - Keep user (can re-setup later)
   - Remove user only (keep home directory)
   - Remove user and home directory (complete cleanup)
7. **Verify** ACLs are gone and ownership unchanged

After removal, **log out and back in** to deactivate group membership.

### Manual ACL Removal

To remove ACLs from a specific directory manually:

```bash
# Remove ACL for claude-code user
sudo setfacl -R -x u:claude-code /path/to/directory

# Remove default ACL
sudo setfacl -R -d -x u:claude-code /path/to/directory

# Verify removed
getfacl /path/to/directory | grep claude-code
# (should return nothing)
```

## Troubleshooting

### Permission Denied Errors

```bash
# Check ACLs
getfacl ~/projects/dx-claude

# Reapply if missing
cd skills/setup-acl-sandbox
sudo ./setup-sandbox.sh
```

### Group Membership Not Working

```bash
# Verify membership
groups

# Should include: claude-code
# If not, log out and back in
```

### "~/.local/bin not in PATH" Warning

If you see this when starting Claude as `claude-code`, the sudoers `secure_path` needs updating:

```bash
cd skills/setup-acl-sandbox
sudo ./setup-passwordless-sudo.sh
```

This regenerates the sudoers file with `/home/claude-code/.local/bin` in `secure_path`.

### sudo Asks for Password

If `sudo -u claude-code claude` asks for a password, the sudoers entry path may not match the binary path. Re-run:

```bash
cd skills/setup-acl-sandbox
sudo ./setup-passwordless-sudo.sh
```

This detects the current claude binary location (preferring `/usr/local/bin/claude`) and creates a matching sudoers entry.

## Passwordless Sudo

The setup script (Step 6) optionally configures passwordless sudo. You can also run it standalone:

```bash
cd skills/setup-acl-sandbox
sudo ./setup-passwordless-sudo.sh
```

**What it configures:**
- Allows your user to run `claude` as `claude-code` without a password
- Sets `secure_path` to include `/home/claude-code/.local/bin`, the claude binary directory, and standard system paths
- Preserves `CLAUDE_DANGEROUSLY_SKIP_PERMISSIONS` environment variable

**Sudoers file:** `/etc/sudoers.d/claude-code`

**Optional shell alias** (add to `~/.bashrc` or `~/.zshrc`):

```bash
alias claude='sudo -u claude-code claude'
alias claude-unsafe='command claude'  # Escape hatch to run as yourself
```

**Why this is secure:**
- Only allows running `claude` command as `claude-code` user
- Doesn't grant passwordless sudo for other commands
- ACL sandbox still restricts filesystem access
- Can be easily revoked by deleting `/etc/sudoers.d/claude-code`
- PATH is explicitly controlled via secure_path directive

## AWS Credential Proxy

When Claude Code uses AWS Bedrock, it obtains credentials via `awsCredentialExport` in settings. The default command (`aws-vault exec ... --json`) fails when running as `claude-code` because aws-vault needs access to the main user's credential backend (Keychain on macOS, secret-service on Linux).

The credential proxy solves this with a wrapper script that auto-detects the running user and re-invokes itself as the main user when needed.

### How It Works

1. Claude Code executes `awsCredentialExport`: `/path/to/scripts/get-aws-credentials.sh be-eu1`
2. The script detects it's running as `claude-code` (not the main user)
3. It re-invokes itself via `sudo -u <main-user>` (allowed by a dedicated sudoers entry)
4. Now running as the main user, it calls `aws-vault exec ... --json`
5. Only temporary session credentials (AccessKeyId, SecretAccessKey, SessionToken) are output
6. Claude Code uses these for AWS Bedrock API calls

### Setup

```bash
cd skills/setup-acl-sandbox
sudo -E ./setup-aws-credential-proxy.sh
```

Or configure during sandbox setup (Step 7 prompt).

No changes to `.claude/settings.json` are needed — it already contains the correct default:

```json
"awsCredentialExport": "./scripts/get-aws-credentials.sh be-eu1"
```

`start-claude.sh` sets the repo root as the working directory, so the relative path always resolves correctly.

This command works for both users:
- **As main user**: Executes aws-vault directly
- **As claude-code**: Re-invokes via `sudo -u <main-user>`, then runs aws-vault

### Testing

```bash
# Test as main user
/home/YOUR_USER/projects/dx-claude/scripts/get-aws-credentials.sh be-eu1

# Test as claude-code
sudo -u claude-code /home/YOUR_USER/projects/dx-claude/scripts/get-aws-credentials.sh be-eu1
```

Both should produce identical JSON output with `Credentials.AccessKeyId`, `SecretAccessKey`, and `SessionToken`.

### Security Properties

- **Limited sudoers entry**: `claude-code` can ONLY run this one specific script as the main user
- **Input validation**: Profile argument validated against `^[a-zA-Z0-9_-]+$` to prevent injection
- **Session credentials only**: Output contains only temporary STS session credentials, not long-term IAM keys
- **No direct access**: `claude-code` never touches aws-vault or the credential backend directly

**Note on script location**: The wrapper script lives in the repository, which is writable by `claude-code` via ACLs. For hardened setups, you can copy it to `/usr/local/bin/` (owned by root) and point the sudoers entry there instead.

### Removal

```bash
cd skills/setup-acl-sandbox
sudo ./remove-aws-credential-proxy.sh
```

Or it will be removed automatically during `sudo ./remove-sandbox.sh`.

## Why This Works

1. **User Isolation** - `claude-code` is a separate user with limited access
2. **ACL Permissions** - Only specified directories grant access
3. **Ownership Preserved** - Your files remain yours (`1000:1000`)
4. **Default Deny** - Everything not explicitly allowed is denied

This creates a secure perimeter where `--dangerously-skip-permissions` becomes much safer because the OS enforces restrictions, not just Claude Code.
