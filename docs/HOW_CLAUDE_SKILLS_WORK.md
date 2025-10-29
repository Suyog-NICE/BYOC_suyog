# How Claude Skills Actually Work

*Based on reverse engineering Claude Code's implementation and empirical testing*

## Overview

Claude Skills are modular capabilities that extend Claude's functionality in Claude Code. This document describes how they **actually work** based on testing, not just the official specification.

## Key Findings: Spec vs Reality

The [official Skills specification](https://github.com/anthropics/skills/blob/main/agent_skills_spec.md) differs significantly from the actual implementation:

| Feature | Official Spec | Actual Implementation |
|---------|---------------|----------------------|
| Directory/Name relationship | "must match" | Directory name is skill name, YAML name is display only |
| `metadata` field | Optional field | **Not implemented** - completely ignored |
| `allowed-tools` format | Not specified | Comma-separated string works, YAML array fails |
| `when_to_use` field | Not mentioned | **Works** - gets appended to description |

## Directory Structure

**Required Structure:**
```
.claude/skills/
└── skill-directory-name/    # This becomes the skill invocation name
    └── SKILL.md            # Required entry point
```

**Key Rules:**
- ✅ Directory name = skill invocation name
- ✅ YAML `name` field = human-readable display name only
- ✅ Nested directories are **NOT supported**
- ✅ Each skill must be in its own directory
- ✅ `SKILL.md` is the required entry point

## YAML Frontmatter: What Actually Works

### Confirmed Working Fields

```yaml
---
name: "Human Readable Name"           # Display name only
description: "What the skill does"    # MUST be single line due to parsing limitations
when_to_use: "When to invoke this"    # Gets appended to description for matching
allowed-tools: "tool1, tool2, tool3" # Comma-separated string format ONLY
---
```

### Field Details

**`name`:**
- Used for human-readable display purposes only
- Directory name is the actual skill invocation name

**`description`:**
- **CRITICAL**: Must be on a single line due to YAML parsing limitations
- Primary field for Claude's skill matching logic
- If missing, falls back to first line of skill content

**`when_to_use`:**
- Not in official spec but **actually works**
- Gets appended to description with " - " separator
- Critical for skill discovery and matching

**`allowed-tools`:**
- **Use comma-separated string format:** `"tool1, tool2"`
- **Avoid YAML array format:** `["tool1"]` causes double-encoding bug
- Supports wildcards: `"*"` allows all tools
- Supports MCP tool names: `"mcp__atlassian__jira_create_issue"`

## Fields That Don't Work

**Confirmed Non-Functional:**
- ❌ `metadata` - Not implemented despite being in spec
- ❌ YAML array format for `allowed-tools` - Causes parsing bug
- ❌ Nested directory organization

**Unconfirmed:**
- ❓ `license` - Mentioned in spec but not confirmed functional
- ❓ `argument-hint` - Present in code but not confirmed functional
- ❓ `version` - Present in code but not confirmed functional

## Best Practices

### 1. Optimal YAML Structure
```yaml
---
name: "Human Readable Name"
description: "Clear single-line description of what the skill does"
when_to_use: "Specific trigger conditions for skill invocation"
allowed-tools: "tool1, tool2, tool3"
---

# Skill Content
Step-by-step instructions for Claude...
```

### 2. Directory Naming
- Use kebab-case: `jira-story-creation`
- Be descriptive: `kibana-chat-flow-investigation`
- Avoid generic names: `helper`, `utility`

### 3. Tool Specifications
```yaml
# ✅ GOOD - Comma-separated string
allowed-tools: "Read, Write, mcp__atlassian__jira_create_issue"

# ✅ GOOD - Wildcard for unrestricted access
allowed-tools: "*"

# ❌ BAD - YAML array causes double-encoding
allowed-tools: ["Read", "Write"]
```

### 4. Description Writing
- **Must be single line** (parsing limitation)
- Be specific about what the skill does
- Use `when_to_use` for additional matching context
- Avoid line breaks or complex formatting in description

## Common Pitfalls

1. **Multi-line descriptions**: Causes YAML parsing issues
2. **YAML Array Format**: Causes double-encoding bug for `allowed-tools`
3. **Missing `when_to_use`**: Reduces skill discoverability
4. **Generic descriptions**: Poor skill matching
5. **Relying on `metadata`**: Field doesn't work
6. **Nested directories**: Not supported

## Testing Your Skills

To verify a skill is working correctly:

1. **Test Discovery**: Ensure Claude can find and invoke your skill
2. **Validate Tool Restrictions**: Check if `allowed-tools` actually restricts usage
3. **Description Testing**: Verify `description` and `when_to_use` enable proper matching

## Conclusion

Claude Skills are simpler than the official spec suggests, but the implementation has specific quirks and limitations. Understanding the actual behavior rather than relying on documentation is crucial for successful skill development.

**Key Takeaway**: Use empirically validated features only. Avoid spec features that aren't actually implemented.
