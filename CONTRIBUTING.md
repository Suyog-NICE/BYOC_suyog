# Contributing to DX Claude

Quick guide for contributing to the DX Claude development environment.

## Getting Started

1. **Setup**: Follow [README.md](./README.md) to set up your local environment
2. **Understand the system**: Read [CLAUDE_LOCAL_DEVELOPMENT.md](./CLAUDE_LOCAL_DEVELOPMENT.md) and [skills/SKILLS.md](skills/SKILLS.md)
3. **Branch naming**: Use `DE-12345-description` format following DX Branching Strategies

## Critical Warnings

**MCP Server Upgrades**: MCP servers in `.mcp.json.dist` must use specific versions (never `latest`) as upgrades can break tool references across skills, documentation, and configurations. Always use the `mcp-server-upgrade-validation` skill after upgrading MCP servers to systematically validate and update all references.
