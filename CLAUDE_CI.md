# DX Claude Repository - CI Specific Instructions

This repository is the **DX development environment** for multi-repo parallel work. When working here in CI mode, follow these dx-claude specific guidelines:

## Repository Structure Understanding

- **You start in the root dx-claude repo** - DX claude setup is centralized here
- **Skills are available in `skills/`** - Use `/skills` command to see available specialized workflows
- **Main repos are in `repos/`** - Place for canonical checkouts (don't work directly here)
- **Task-based work happens in `tasks/` subdirectories** - Each task has isolated git worktrees (you don't need to use this in CI mode)

## Quick Wins for DX-Claude Repository

✅ **Excellent for:**
- Improving system prompts like CLAUDE.md, SUPERVISOR.md, CLAUDE_CI.md and GLOBAL_CLAUDE_CI.md
- Documentation improvements
- Developing new skills in `skills/` directory
- Analyzing MCP configurations and security setup

⚠️ **Limited capability:**
- `tmux` is not installed integration or parallel work features
- Limited MCP servers: GitHub MCP always available, ChromaDB MCP available for long-term memory, Atlassian MCP depends on user configuration

## IMPORTANT

This repository enables the entire DX development workflow - changes here impact all team development!
