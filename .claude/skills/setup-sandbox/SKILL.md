---
name: "Setup Native Sandbox"
description: "Check and configure prerequisites for Claude Code's native sandbox (Seatbelt on macOS, bubblewrap on Linux)"
when_to_use: "User wants to verify or enable Claude Code's native sandbox, sees bwrap errors, is setting up a new development environment, or wants to customize sandbox filesystem restrictions"
allowed-tools: "*"
---

# Setup Native Sandbox

## Purpose

Verify that the system meets all prerequisites for Claude Code's built-in sandbox mode. The native sandbox uses OS-level primitives to enforce filesystem and network isolation.

## Platform Support

| Platform | Mechanism | Prerequisites |
|----------|-----------|---------------|
| **macOS** | Seatbelt | None (built-in) |
| **Linux** | bubblewrap + socat | `sudo apt install bubblewrap socat` |
| **WSL2** | bubblewrap + socat | Same as Linux |
| **WSL1** | Not supported | Requires WSL2 |

## What the Native Sandbox Restricts

- **Filesystem writes** to explicitly allowed directories only
- **Filesystem reads** of sensitive files (`.env`, secrets, shell configs)
- **Network access** to whitelisted hosts only
- **Command execution** scope for all child processes

## What It Does NOT Restrict

- OS-level file reads by the running user (use the ACL sandbox for that — see `setup-acl-sandbox` skill)

## Quick Check

```bash
# Run the prerequisite check script
bash skills/setup-sandbox/check-sandbox-prerequisites.sh

# Silent mode (exit code only: 0=ok, 1=not met)
bash skills/setup-sandbox/check-sandbox-prerequisites.sh --silent
```

## Enabling the Sandbox

The simplest way to enable the sandbox is the `/sandbox` command inside Claude Code — it toggles `sandbox.enabled` in `settings.local.json` and takes effect immediately (no restart needed).

The sandbox ships **disabled by default** in the dist template. The `settings.local.json.dist` already includes the full sandbox configuration with sensible defaults:

```json
"sandbox": {
  "enabled": false,
  "autoAllowBashIfSandboxed": true,
  "allowUnsandboxedCommands": true,
  "excludedCommands": ["git:*", "gh:*"],
  "filesystem": {
    "denyRead": [
      "./.env",
      "./.mcp.json",
      "./.mcp.kibana.json",
      "~/.bashrc"
    ]
  }
}
```

Key settings explained:
- **`autoAllowBashIfSandboxed`** — bash commands are auto-approved without prompting while restricted by sandbox boundaries
- **`excludedCommands`** — commands that run outside the sandbox entirely. `git:*` and `gh:*` are excluded because they use SSH connections to `github.com` which the sandbox's network allowlist blocks (it only allows HTTPS). Without this, every `git push`/`fetch`/`pull` would fail with DNS resolution errors. **Important:** the `:*` suffix is required — bare `"git"` only matches the command with zero arguments, while `"git:*"` matches `git push`, `git fetch`, etc. (see [claude-code#29274](https://github.com/anthropics/claude-code/issues/29274))
- **`denyRead`** — the dist template excludes `.env.dist` from the default deny list (since it's a template without real secrets) and adds `.mcp.json` files (which contain API tokens)

## Viewing Your Sandbox Filesystem Config

The sandbox configuration is injected into Claude's system context at session start. To see your active config, ask Claude:

```
Print the full sandbox filesystem config from your system context
```

Claude will output the complete JSON including read deny lists, write allowlists, and network restrictions specific to your environment.

## Filesystem Configuration

### Default Read Restrictions (`read.denyOnly`)

The sandbox allows reading the entire filesystem **except** paths in `denyOnly`:
- `.env` files (may contain secrets)
- `.env.dist` template files
- `secrets/` directories
- `~/.bashrc` (shell configuration)

Files in `denyOnly` are bind-mounted to `/dev/null` by bubblewrap. They appear as character devices (`crw-rw-rw-`) instead of regular files, which can cause `git status` and `git stash` to fail with "unsupported file type" errors.

### Default Write Restrictions (`write.allowOnly` + `write.denyWithinAllow`)

Writes are restricted to an explicit allowlist (current directory `.`, `/tmp/claude`, debug logs, etc). Within the allowed paths, `denyWithinAllow` blocks:
- **Settings files** — prevents Claude from modifying its own configuration
- **`.claude/skills`** — prevents Claude from modifying its own instructions (prompt injection protection)
- **Git internals** (`HEAD`, `objects`, `refs`, `hooks`, `config`) — prevents direct git database manipulation

### Customizing Filesystem Restrictions in settings.local.json

You can **add** paths to the `denyRead` list in `.claude/settings.local.json`:

```json
{
  "sandbox": {
    "enabled": true,
    "autoAllowBashIfSandboxed": true,
    "allowUnsandboxedCommands": true,
    "filesystem": {
      "denyRead": [
        "./.env",
        "./.mcp.json",
        "./.mcp.kibana.json",
        "~/.bashrc"
      ]
    }
  }
}
```

**Important: Settings can only tighten restrictions, never loosen them.** The `denyRead` list is **merged** with Claude Code's built-in defaults — your entries are added on top. You cannot remove default-denied paths (like `.env.dist` or `./secrets`) from the deny list. This is a security-by-design pattern: user settings extend protections, they don't override them.

In the example above, `.mcp.json` and `.mcp.kibana.json` (which contain API tokens) are added to the deny list. The default entries (`.env.dist`, `./secrets`, etc.) remain denied regardless.

#### Available filesystem settings

| Key | Description |
|-----|-------------|
| `denyRead` | Additional paths to deny reading (merged with defaults) |
| `allowWrite` | Additional paths to allow writing |
| `denyWrite` | Additional paths to deny writing |

#### Path prefixes

| Prefix | Meaning | Example |
|--------|---------|---------|
| `//` | Absolute filesystem path | `//tmp/build` -> `/tmp/build` |
| `~/` | Home directory | `~/.kube` -> `$HOME/.kube` |
| `./` or none | Relative to project root | `./secrets` |

### Hardcoded Protections (Cannot Be Overridden)

The `write.denyWithinAllow` list is enforced by Claude Code and **cannot be customized**:
- `.claude/settings.json` and `.claude/settings.local.json`
- `.claude/skills` directory
- Git internal files (`HEAD`, `objects`, `refs`, `hooks`, `config`)

**Workaround:** Use `dangerouslyDisableSandbox: true` on individual Bash/Write tool calls. This prompts the user for approval, maintaining security through human oversight.

### Git worktrees are incompatible with bwrap sandbox

**The bwrap sandbox does not work inside git worktrees** ([claude-code#17374](https://github.com/anthropics/claude-code/issues/17374), open as of March 2026). ALL sandboxed bash commands fail with:

```
bwrap: Can't mkdir parents for /path/to/worktree/.git/hooks: Not a directory
```

**Root cause:** Git worktrees use a `.git` **file** (containing `gitdir: ...`) instead of a `.git` directory. bwrap tries to bind-mount `.git/hooks` as part of `denyWithinAllow` protection but fails because `.git` is a file. Additionally, `denyWithinAllow` rules block writes to `.git/worktrees/<name>/HEAD`, `ORIG_HEAD`, etc.

**Impact on SUPERVISOR mode:** Task workers spawned via `scripts/new-task.sh` use git worktrees. The Supervisor must be started with sandbox **disabled** (`/sandbox` to toggle off), or all task workers will fail.

Adding `"git:*"` to `excludedCommands` only helps git commands themselves — all other sandboxed commands (`ls`, `npm`, `composer`, etc.) still fail because bwrap cannot initialize in a worktree directory.

**Workarounds:**
- Disable the native sandbox for SUPERVISOR sessions
- Use the ACL sandbox (`setup-acl-sandbox` skill) instead, which provides OS-level restrictions without bwrap

### Symlinks and bubblewrap

Bubblewrap cannot handle symlinks pointing to directories — it tries to recreate the symlink target as a file, causing `bwrap: Can't create file at <path>: Is a directory`. This is why `.claude/skills/` is the physical directory and `skills` is a convenience symlink (not the reverse). See [CHANGELOG.md](../../../CHANGELOG.md) for details.

## Fixing Common Issues (Linux)

### bwrap or socat not installed

```bash
# Ubuntu/Debian
sudo apt-get install bubblewrap socat

# Fedora
sudo dnf install bubblewrap socat
```

### AppArmor blocking user namespaces (Ubuntu 23.10+, 24.04)

Error: `bwrap: loopback: Failed RTM_NEWADDR: Operation not permitted`

**Option A — System-wide (simple):**
```bash
sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
# Persist across reboots:
echo 'kernel.apparmor_restrict_unprivileged_userns=0' | sudo tee /etc/sysctl.d/99-bwrap.conf
```

**Option B — Unconfine bwrap only (targeted):**
```bash
sudo ln -s /etc/apparmor.d/usr.bin.bwrap /etc/apparmor.d/disable/
sudo apparmor_parser -R /etc/apparmor.d/usr.bin.bwrap
```

### Container environments

If neither AppArmor fix is viable (e.g. inside a restricted container), disable the sandbox via `/sandbox`.

## Combining with ACL Sandbox

For maximum security (recommended for agent teams), use both layers:
- **Native sandbox** (this skill): restricts Claude's command scope and network access
- **ACL sandbox** (`setup-acl-sandbox` skill): restricts OS-level file access even if Claude's own permission checks are bypassed

## Reference

- Official docs: https://code.claude.com/docs/en/sandboxing
- Settings docs: https://code.claude.com/docs/en/settings
- ACL sandbox: `skills/setup-acl-sandbox/SKILL.md`
