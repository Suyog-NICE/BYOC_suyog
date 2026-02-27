---
name: "Setup Native Sandbox"
description: "Check and configure prerequisites for Claude Code's native sandbox (Seatbelt on macOS, bubblewrap on Linux)"
when_to_use: "User wants to verify or enable Claude Code's native sandbox, sees bwrap errors, or is setting up a new development environment"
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

Toggle sandbox on/off with the `/sandbox` command inside Claude Code. When enabled with `autoAllowBashIfSandboxed: true` (default in `settings.local.json`), bash commands are auto-approved without prompting while still being restricted by the sandbox boundaries.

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
- ACL sandbox: `skills/setup-acl-sandbox/SKILL.md`
