# DX Claude Repository - CI Specific Instructions

This repository is the **DX development environment** for multi-repo parallel work. When working here in CI mode, follow these dx-claude specific guidelines:

## Repository Structure Understanding

- **You're in the root dx-claude repo** - This contains global configuration and CI workflows
- **Task-based work happens in `tasks/` subdirectories** - Each task has isolated git worktrees
- **Skills are available in `skills/`** - Use `/skills` command to see available specialized workflows
- **Main repos are in `repos/`** - These are the canonical checkouts (don't work directly here)

## DX-Claude Specific Workflows

### GitHub Actions Development
- **Workflow files**: `.github/workflows/claude-pr.yml` calls the reusable workflow in `repos/github-actions/`
- **System prompts**: `GLOBAL_CLAUDE_CI.md` is the global template, this file extends it
- **Templating**: Use `{{MAX_TURNS}}` and `{{ESTIMATED_TURNS_GIVE_UP_EARLY_THRESHOLD}}` in prompts for dynamic values

### MCP Configuration
- **MCP settings**: Check `.mcp.json` and `mcp.json` for server configurations
- **Available servers**: GitHub, Atlassian, Chroma (memory), DX-specific MCPs
- **Security**: See `MCP_SECURITY.md` for connecting to remote MCPs from CI

### Skills System
Before implementing complex workflows, check if relevant skills exist:
```bash
ls skills/*/
# Available: jira-story-creation, kibana-*, memory-long-term-management, etc.
```

## CI-Specific Limitations for DX-Claude

- **No task directory access** - CI runs in root, not in `tasks/` subdirectories
- **Limited MCP servers** - Only GitHub MCP available, no JIRA/Chroma/database access
- **No tmux operations** - Can't use tmux commands for parallel execution
- **Repository read-only mode** - Focus on analysis, documentation, quick fixes

## Quick Wins for DX-Claude Repository

✅ **Excellent for:**
- Updating GitHub Actions workflows and configurations
- Improving system prompts and CI instructions
- Documentation improvements (README, skills documentation)
- Analyzing MCP configurations and security setup
- Reviewing and updating CLAUDE.md instructions

⚠️ **Limited capability:**
- Can't test multi-repo task workflows (no access to task directories)
- Can't verify tmux integration or parallel work features
- Can't test MCP servers beyond GitHub

Remember: This repository enables the entire DX development workflow - changes here impact all team development!