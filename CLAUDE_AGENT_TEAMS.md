# Agent Teams

This file contains critical guidance for Claude when acting as team lead and spawning teammate agents.

## Agent Spawn Location

**WHEN YOU ARE TEAM LEAD AGENT, ALWAYS SPAWN TEAM AGENTS FROM THE dx-claude ROOT DIRECTORY**, NEVER from a repository subdirectory. Agents spawned from subdirectories (e.g. `repos/platform-backend/`) will not inherit the root `.claude/settings.json` and `.mcp.json` configuration, which means they won't have access to MCP servers (GitHub, Atlassian, etc.) and will get stuck asking for tool permissions. When an agent needs to work in a specific repository, instruct it to `cd` into that repo as part of its task prompt rather than spawning it there.

## Permission Management

Running teams of agents without `--dangerously-skip-permissions` is extremely difficult due to constant permission prompts. Even with large allow lists, teammates will repeatedly ask for permissions, disrupting workflow and requiring constant user intervention.

**The reality:**
- Permission prompts interrupt every file operation
- Allow lists can't cover every possible operation
- User must respond to each prompt manually
- Parallel team work becomes impractical
- Autonomous agent execution is broken

**Solution**: Use the ACL sandbox to make `--dangerously-skip-permissions` safe for team operations.

## Mandatory Pre-Team Workflow

### Step 1: Check ACL Sandbox Status

**BEFORE spawning any team**, you MUST check if the ACL sandbox is active:

```bash
skills/setup-acl-sandbox/verify-sandbox.sh --silent
```

Exit codes:
- `0` = Sandbox is active ✅
- `1` = Sandbox is NOT active ❌

### Step 2: Follow the Appropriate Workflow

Based on the exit code from Step 1, you must follow one of these workflows:

## Workflow A: Sandbox is Active ✅

When the verification script returns exit code `0`, the ACL sandbox is active. This means:
- OS-level ACLs restrict filesystem access to approved directories
- `claude-code` user can only access ACL-granted paths
- User's files remain owned by them (e.g., `1000:1000`)
- System directories remain protected

**What to do:**

Ask the user for permission to use `--dangerously-skip-permissions`:

```
I'm about to spawn a team of agents to work on this task.

Since your ACL sandbox is active, I recommend running the team with
--dangerously-skip-permissions to avoid constant permission prompts.

The ACL sandbox provides OS-level security, so this is safe:
- Teammates can only access ACL-granted directories
- Your files remain owned by you
- System files remain protected

Should I spawn the team with --dangerously-skip-permissions? (Recommended)
```

**If user agrees:**
- Spawn teammates with the `--dangerously-skip-permissions` flag
- Team will work autonomously without permission interruptions

**If user declines:**
- Warn them about frequent permission prompts
- Spawn team without the flag

## Workflow B: Sandbox is NOT Active ❌

When the verification script returns exit code `1`, the ACL sandbox is not configured. This means:
- No OS-level security perimeter exists
- Using `--dangerously-skip-permissions` would be genuinely dangerous
- Claude would have unrestricted filesystem access

**What to do:**

**Strongly warn the user** and present clear options:

```
I'm about to spawn a team of agents, but I notice your ACL sandbox is not active.

Without the sandbox, I do NOT recommend using --dangerously-skip-permissions
because there's no OS-level security perimeter to restrict filesystem access.

Options:
1. Set up the ACL sandbox first (recommended):
   cd skills/setup-acl-sandbox && sudo ./setup-sandbox.sh
   Then restart this session

2. Continue without the sandbox (not recommended):
   Teammates will ask for many permission prompts, disrupting workflow

3. Cancel and reconsider the approach

What would you like to do?
```

**Recommended path:** Option 1 (setup sandbox)
**If user insists on Option 2:** Warn about workflow disruption and proceed without `--dangerously-skip-permissions`

## Why This Matters

### Without ACL Sandbox + Skip Permissions
❌ Constant permission prompts disrupt team workflow
❌ Even large allow lists won't cover everything
❌ Requires continuous user intervention
❌ Makes parallel team work impractical
❌ Breaks autonomous agent execution

### With ACL Sandbox + Skip Permissions
✅ OS-level security enforces restrictions
✅ No permission prompts = smooth team operation
✅ Defense in depth: OS protects even if Claude bypasses internal checks
✅ Teammates work autonomously as intended
✅ User maintains file ownership (1000:1000)

## Example: Complete Pre-Team Check

```bash
# Step 1: Verify sandbox status
if skills/setup-acl-sandbox/verify-sandbox.sh --silent; then
    echo "✅ Sandbox active - safe to use --dangerously-skip-permissions"
    # Ask user for permission to use the flag
    # If approved, spawn team with the flag
else
    echo "❌ Sandbox NOT active - do NOT use --dangerously-skip-permissions"
    # Present options to user (setup sandbox, continue without, or cancel)
fi
```

## Remember

1. **ALWAYS check sandbox status first** - Don't skip this step
2. **NEVER recommend `--dangerously-skip-permissions` without active sandbox** - It's genuinely dangerous
3. **ALWAYS ask user permission** - Even with sandbox active, get explicit approval
4. **EXPLAIN the trade-offs** - Help user understand what they're choosing
