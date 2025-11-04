---
name: "MCP Server Upgrade Validation"
description: "Systematic validation of MCP server tool references across all documentation, skills, agents, and configuration files to ensure compatibility after MCP server upgrades"
when_to_use: "Before and after upgrading MCP servers to validate that all tool references remain valid and update any that have changed"
allowed-tools: "Bash, Glob, Grep, Read, Edit, Write, TodoWrite"
---

# MCP Server Upgrade Validation

## Purpose

This skill provides a systematic approach to validate and update all MCP server tool references across the dx-claude repository when upgrading MCP servers. It prevents broken workflows due to tool name changes, consolidations, or removals in newer MCP server versions.

## When to Use This Skill

**ALWAYS use this skill when:**
- Upgrading any MCP server version in `.mcp.json.dist`
- Adding new MCP servers to the environment
- Troubleshooting MCP tool reference issues
- Performing repository-wide MCP compatibility audits

**Use AFTER MCP server upgrades** to validate that all tool references still work with the new version.

## Why Version Pinning is Critical

MCP server updates can introduce breaking changes that affect tool names, signatures, permissions, and functionality across the entire dx-claude ecosystem. Using `latest` or unpinned versions risks:
- Breaking existing skills when tools are renamed or removed
- Invalidating documentation and examples
- Causing permission errors when tool names change
- Disrupting development workflows unexpectedly

**Always use specific versions** in `.mcp.json.dist` (e.g., `v0.20.1`, never `latest`) to maintain stability and control when changes are introduced.

## No Backward Compatibility Policy

This repository **intentionally does not maintain backward compatibility** with older MCP tool versions when upgrading. Here's why:

- **Old tools literally don't exist** in the new MCP server version
- **Update all references along with the actual MCP tool update** - no mixed old/new tool names across files
- **Simpler maintenance** - no juggling multiple tool versions
- **Each commit is a consistent working state** - no broken references within any commit
- **Want old version?** Just checkout an older commit

When upgrading MCP servers, update all references in the same PR to maintain a consistent, working state.

## Validation Protocol

### Phase 1: Systematic File Analysis

Analyze these file categories in order:

#### 1. Core Configuration Files
- `.mcp.json.dist` - MCP server definitions
- `.claude/settings*.json` - Tool permissions
- `.mcp.json` (if exists) - Local overrides

**Important Configuration File Distinction**:
- `.mcp.json.dist` - Distribution template for shared/public MCP servers
- `.mcp.json` - Local configuration (may contain personal/development servers)
- `.claude/settings*.json` - Tool permissions and enabled server lists

**Expected Behavior**: Local-only servers (like `dx-mcp-server`) appearing in `.mcp.json`
but not in `.mcp.json.dist` is **normal and correct**, not an issue to fix.

#### 2. Skills Documentation
- `skills/*/SKILL.md` - All skill files
- `skills/SKILLS.md` - Master skills index
- Look for `allowed-tools` and tool usage in descriptions

#### 3. Agent Configurations
- `.claude/agents/*.md` - Agent tool lists
- Focus on `tools:` declarations in frontmatter

#### 4. Core Documentation
- `CLAUDE.md` - Main instructions
- `CLAUDE_LOCAL_DEVELOPMENT.md` - Local dev instructions
- `CLAUDE_CI.md` - CI-specific instructions
- `GLOBAL_CLAUDE_CI.md` - Global CI instructions
- `SUPERVISOR.md` - Supervisor instructions
- `README.md` - Setup documentation

#### 5. Workflow Documentation
- `.github/workflows/README.md` - Workflow examples
- `.github/workflows/*.yml` - Actual workflow files
- Any workflow-related documentation

#### 6. Repository-Specific Documentation
- Any `.github/instructions/` directories
- Repository-specific skill directories

### Phase 2: Find and Update References

1. **Search for MCP tool references:**
   ```bash
   # Count references by server type
   grep -r "mcp__github__" . --include="*.md" --include="*.json" 2>/dev/null | wc -l
   grep -r "mcp__atlassian__" . --include="*.md" --include="*.json" 2>/dev/null | wc -l
   grep -r "mcp__" . --include="*.md" --include="*.json" 2>/dev/null | grep -v "mcp__github__" | grep -v "mcp__atlassian__" | wc -l

   # Find outdated patterns (exclude vendor/tasks/repos directories)
   grep -r "github_get_pull_request\|github_search_pull_requests" . --include="*.md" --include="*.json" 2>/dev/null | grep -v "vendor/" | grep -v "tasks/" | grep -v "repos/"
   grep -r "getJiraIssue\|CamelCase.*MCP" . --include="*.md" --include="*.json" 2>/dev/null | grep -v "vendor/" | grep -v "tasks/" | grep -v "repos/"
   ```

2. **Update files systematically:**
   - Configuration files first (`.claude/settings*.json`)
   - Skills and agents
   - Documentation and examples

### Search Scope Optimization

**Include These Directories**:
- Root documentation files (CLAUDE*.md, README.md, etc.)
- `skills/` - Active skill definitions
- `protocols/` - Reference documentation
- `.claude/` - Configuration and agent files
- `.github/` - Workflow documentation

**Exclude These Directories**:
- `vendor/` - Dependency artifacts (contains unrelated references)
- `tasks/*/repos/` - Task-specific repository copies
- `repos/*/vendor/` - Repository dependency caches

**Reasoning**: Focus validation on actual configuration and documentation files,
not cached dependencies that contain unrelated tool references.

### Phase 3: Verify Updates

1. **Check for old tool names that weren't updated:**
   ```bash
   grep -r "get_pull_request" **/*.md **/*.json  # Example: find old naming
   ```

2. **Test critical workflows:**
   - Test key skills with updated tools
   - Verify MCP connectivity
   - Check permission configurations

## Common Change Patterns

**GitHub MCP:** `get_*` → `*_read`, tool consolidation (e.g., `get_pull_request_*` → `pull_request_read`)
**Atlassian MCP:** CamelCase → snake_case (e.g., `getJiraIssue` → `jira_get_issue`)

## Troubleshooting

**Tool not found:** Check if renamed or removed in new version
**Permission denied:** Update `.claude/settings*.json` with new tool names
**Skill fails:** Tool signature may have changed or been consolidated
**Tool removed without replacement:** Ask the user how to proceed - whether to remove the functionality, find an alternative approach, or use a different tool

## Validation Checklist

After upgrading MCP server versions:

- [ ] Run grep searches to find all MCP tool references
- [ ] Update configuration files, skills, and documentation
- [ ] Test affected workflows
- [ ] Verify no broken references remain

## Best Practices

1. **Always use specific versions** in `.mcp.json.dist`
2. **Update all references in the same PR** when upgrading MCP servers
3. **Test before committing** upgraded configurations
4. **Document breaking changes** in commit messages

---

**Remember**: MCP server upgrades can have far-reaching effects across the entire dx-claude ecosystem. Systematic validation prevents workflow disruptions and maintains development productivity.