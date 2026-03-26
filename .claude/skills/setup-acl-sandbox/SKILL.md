---
name: "Setup ACL Sandbox"
description: "Configure ACL-based sandbox for Claude Code to safely use --dangerously-skip-permissions"
when_to_use: "User wants to run Claude Code with filesystem restrictions using Linux ACLs"
allowed-tools: "*"
---

# Setup ACL Sandbox

> **Linux only.** This skill relies on Linux-specific tools (`setfacl`/`getfacl`, `useradd`/`groupadd`/`usermod`, `getent`, Linux-style `stat -c`) and will not work on macOS. macOS uses a completely different ACL system (`chmod +a`) and different user management (`dscl`, `sysadminctl`). See the `setup-acl-sandbox-macos` skill for the macOS version.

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
- **Bidirectional ACLs** — files created by `claude-code` are automatically accessible to your user (e.g., editable in PHPStorm)
- **Proper gitconfig** — `claude-code` gets its own `.gitconfig` with `safe.directory = *` (no dubious ownership errors) and your git identity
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
3. **Configure git** for `claude-code` — creates a real `.gitconfig` with `safe.directory = *` and copies your git identity (name, email, credential helpers)
4. **Apply bidirectional ACLs** to your specified directories — both `claude-code` can access your files AND you can access files created by `claude-code`
5. Verify ACL setup
6. **Configure Claude binary ACLs** — traverse permissions, recursive ACLs, default ACLs for version inheritance, and a system-wide symlink at `/usr/local/bin/claude`
7. Optionally configure **passwordless sudo** — so you can run `sudo -u claude-code claude` without entering a password
8. Optionally configure **AWS credential proxy** — so `claude-code` can obtain temporary AWS session credentials via aws-vault running as your user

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

The ACL setup uses one configuration file:

### claude-permissions.conf

Lists directories that `claude-code` should have access to (one per line):

```
# Main development workspace
/home/your-username/projects/dx-claude

# Claude Code configuration directory
/home/your-username/.claude
```

### ACL Entries (generated dynamically)

`setup-sandbox.sh` generates bidirectional ACL entries at runtime using your actual username:

```acl
user:claude-code:rwx              # claude-code can access your files
default:user:claude-code:rwx      # future files inherit claude-code access
user:YOUR_USERNAME:rwx            # you can access claude-code's files
default:user:YOUR_USERNAME:rwx    # future files inherit your access
group:claude-code:rwx             # group-level access
default:group:claude-code:rwx     # future files inherit group access
# On WSL2 only:
other::rwx                        # needed for 9P / Windows IDEs
default:other::rwx                # future files inherit
```

This bidirectional setup ensures:
- Files created by `claude-code` are editable by your user (e.g., in PHPStorm)
- Files created by your user are accessible to `claude-code`
- Default ACLs propagate to newly created files and directories
- On WSL2, files are writable via Windows IDEs that access `\\wsl.localhost\`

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
  default:user:you:rwx           <- Future files inherit your access
  default:user:claude-code:rwx   <- Future files inherit claude-code access
```

**Result:** Both you AND claude-code can access files, regardless of who created them.

## gh CLI Configuration

The setup script (Step 2.6) automatically grants `claude-code` read access to your gh CLI config so that `gh` commands work without a separate login.

**What it does:**
1. Sets ACL `r-x` on `~/.config/gh/` so `claude-code` can enter the directory
2. Sets ACL `r--` on `~/.config/gh/*.yml` (including `hosts.yml` with the OAuth token)
3. Creates a symlink `/home/claude-code/.config/gh` → `~/.config/gh/`

**Result:** `gh auth status` works as `claude-code` and authenticates as your GitHub account.

**Prerequisite:** You must be logged in via `gh auth login` before running setup. If gh config doesn't exist yet, Step 2.6 is skipped with a warning — run setup again after logging in.

**Verification:**
```bash
sudo -u claude-code gh auth status
# Should show: Logged in to github.com account <your-username>
```

**Manual setup** (if you need to add gh CLI access after initial setup):
```bash
setfacl -m u:claude-code:r-x ~/.config/gh/
setfacl -m u:claude-code:r-- ~/.config/gh/hosts.yml
setfacl -m u:claude-code:r-- ~/.config/gh/config.yml
ln -s ~/.config/gh /home/claude-code/.config/gh
```

## Git Configuration

The setup script creates a **real** `.gitconfig` for the `claude-code` user (not a symlink). This solves two problems:

1. **Dubious ownership errors** — `safe.directory = *` allows git to work in repositories owned by other users
2. **Git identity** — Copies `user.name`, `user.email`, credential helpers, and `core.excludesfile` from your gitconfig

If the `.gitconfig` was previously a symlink to your config, the setup script will replace it with a real file.

## Verification

```bash
# Check ownership unchanged
stat -c '%U:%G' ~/projects/dx-claude
# Output: your-username:your-username

# Check ACLs present (bidirectional)
ls -la ~/projects/dx-claude
# Look for "+" in permissions: drwxr-xr-x+

# View ACL details
getfacl ~/projects/dx-claude
# Should show: user:claude-code:rwx AND default:user:your-username:rwx

# Check gitconfig
ls -la /home/claude-code/.gitconfig  # Should NOT be a symlink
sudo -u claude-code git config --global --list | grep safe.directory  # safe.directory=*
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

Or apply manually (replace USERNAME with your actual username):

```bash
sudo setfacl -R -m u:claude-code:rwx,d:u:claude-code:rwx,u:USERNAME:rwx,d:u:USERNAME:rwx,g:claude-code:rwx,d:g:claude-code:rwx /path/to/new/directory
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

1. **Remove ACLs** from all configured directories (including bidirectional entries for main user and claude-code group)
2. **Note gitconfig** status (preserved for reference, can be removed manually)
3. **Remove Claude binary ACLs** (including `/usr/local/bin/claude` symlink)
4. **Remove you** from the `claude-code` group
5. **Remove passwordless sudo** configuration
6. **Remove AWS credential proxy** (sudoers entry)
7. **Optionally remove** the `claude-code` user (you choose):
   - Keep user (can re-setup later)
   - Remove user only (keep home directory)
   - Remove user and home directory (complete cleanup)
8. **Verify** ACLs are gone and ownership unchanged

After removal, **log out and back in** to deactivate group membership.

### Manual ACL Removal

To remove ACLs from a specific directory manually:

```bash
# Remove all sandbox ACLs (replace YOUR_USERNAME)
sudo setfacl -R -x u:claude-code /path/to/directory
sudo setfacl -R -d -x u:claude-code /path/to/directory
sudo setfacl -R -x u:YOUR_USERNAME /path/to/directory
sudo setfacl -R -d -x u:YOUR_USERNAME /path/to/directory
sudo setfacl -R -x g:claude-code /path/to/directory
sudo setfacl -R -d -x g:claude-code /path/to/directory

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

### Files Created by claude-code Not Editable in PHPStorm

**On WSL2 (Windows IDEs via `\\wsl.localhost\`):** The setup script auto-detects WSL2 and adds `other::rwx` to ACL entries. This is necessary because WSL2's 9P protocol does not evaluate POSIX ACLs or group membership — Windows IDEs only see traditional owner/other permission bits. Without `other::rwx`, files created by `claude-code` appear read-only in PHPStorm even though ACLs grant access on the Linux side. This is safe because the ACL sandbox already restricts which directories are accessible.

**On native Linux:** Rerun setup to apply bidirectional ACLs:

```bash
cd skills/setup-acl-sandbox
sudo -E ./setup-sandbox.sh
```

The setup generates bidirectional ACL entries that ensure files created by either user are accessible to both.

### Git "Dubious Ownership" Errors

This means the `.gitconfig` for `claude-code` doesn't have `safe.directory = *`. Rerun setup:

```bash
cd skills/setup-acl-sandbox
sudo -E ./setup-sandbox.sh
```

Or fix manually:

```bash
sudo -u claude-code git config --global safe.directory '*'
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
2. **Bidirectional ACLs** - Both users can access each other's files in configured directories
3. **Proper Git Config** - `claude-code` has its own `.gitconfig` with `safe.directory = *`
4. **Ownership Preserved** - Your files remain yours (`1000:1000`)
5. **Default Deny** - Everything not explicitly allowed is denied

This creates a secure perimeter where `--dangerously-skip-permissions` becomes much safer because the OS enforces restrictions, not just Claude Code.
