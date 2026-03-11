---
name: "Create New Skill"
description: "Guided workflow for creating well-structured skills with proper scope, documentation, and integration into the skills system"
when_to_use: "When user requests creating a new skill or capability that should be documented and reusable"
allowed-tools: "Write, Read, Bash, AskUserQuestion, Glob"
---

# Create New Skill

## Purpose

Guide the creation of well-scoped, maintainable skills that follow dx-claude conventions. This skill helps ensure new skills are:
- **Appropriately sized** (70-120 lines when possible)
- **Clearly documented** (examples, workflows, triggers)
- **Properly integrated** (whitelisted, documented in SKILLS.md, discoverable)

## When to Use This Skill

Use this skill when:
- User requests creating a new skill or capability
- You identify a reusable workflow that deserves documentation
- Creating repository-specific skills for specialized workflows

## Skill Design Philosophy

### Target Length: 70-120 Lines

**Why this matters:**
- Skills are documentation that humans read and maintain
- Shorter skills indicate clear, single-purpose functionality
- Easier to update and comprehend quickly

### When Longer Skills Are Justified

Long skills (200-700 lines) are acceptable when they contain:
- Critical step-by-step procedures where each step is necessary
- Multiple distinct workflows for different scenarios
- Comprehensive examples demonstrating important patterns
- Essential troubleshooting for known failure modes

**Examples:** `memory-long-term-management` (657 lines), `knowledge-base-research` (278 lines)

### Warning Signs of Poor Scope

❌ **Too broad** - Covers multiple problem domains
❌ **Too detailed** - Includes tangential information
❌ **Too prescriptive** - Over-specifies implementation
❌ **Too vague** - Lacks concrete examples

## Skill Creation Workflow

### Step 1: Challenge the Scope

Before creating any skill, ask the user:

```
I want to understand the scope before creating this skill:

1. What specific problem does this solve?
2. Is this a single workflow or multiple related workflows?
3. Could this be broken into smaller, focused skills?
4. Does this overlap with any existing skills?
```

**Use AskUserQuestion tool** to gather this information interactively.

### Step 2: Define the Skill

**Required Information:**
- **Skill name** (kebab-case, descriptive)
- **Description** (one clear sentence)
- **When to use** (specific triggering conditions)
- **Allowed tools** (comma-separated list or "*")

**Location Decision:**
- **Global skill** (`dx-claude/.claude/skills/`) - General-purpose, cross-project
- **Repository skill** (`repos/<repo>/skills/`) - Repository-specific workflows

**Sandbox Note:** The `.claude/skills` directory is in the sandbox's `denyWithinAllow` list, so file creation will fail with "Read-only file system". When writing skill files, use `dangerouslyDisableSandbox: true` on your Bash/Write tool calls. The top-level `skills/` is a convenience symlink to `.claude/skills/` — both paths are sandbox-restricted.

### Step 3: Structure the Content

Basic template:

```markdown
---
name: "Skill Display Name"
description: "One-line description"
when_to_use: "Clear triggering conditions"
allowed-tools: "Tool1, Tool2, or *"
---

# Skill Title

## Purpose
Brief explanation of what this accomplishes.

## When to Use This Skill
- Specific scenarios
- User request examples

## Core Workflow

### Step 1: [Action]
Description with example command/code.

### Step 2: [Action]
Continue with concrete steps...

## Examples
At least one complete, realistic example.

## Best Practices
- Key guidelines
- Common pitfalls to avoid
```

### Step 4: Write Clear Examples & References

**Every skill MUST include:**
- At least one complete example with actual commands/code
- Expected output or results
- Examples that can be copy-pasted and adapted

**For Skills Involving Repetitive Code Changes:**

If documenting patterns done repeatedly (adding SQS queues, API endpoints, feature toggles), include:

```markdown
## Reference Pull Requests

Examples of this pattern in practice:
- [PR #12345](https://github.com/org/repo/pull/12345) - Added notification queue
- [PR #12567](https://github.com/org/repo/pull/12567) - Added analytics queue
```

**Why:** Provides real-world validation, shows variations, enables pattern matching

**When to include:** Infrastructure changes, repetitive code patterns, cross-repo changes
**When NOT to include:** Command wrappers, universal workflows, one-time procedures

### Step 5: Consider Helper Scripts

**For complex or repetitive operations**, create helper scripts alongside the skill:

```bash
.claude/skills/
└── my-skill/
    ├── SKILL.md              # Documentation
    └── helper-script.sh      # Automation
```

**Benefits:**
- ✅ Reduces LLM token usage
- ✅ Automates error-prone steps
- ✅ Provides consistent execution
- ✅ Easier to test and debug

**Example:** `send-message-to-teams` skill uses `send-teams-message.js` to handle complex JSON formatting

**Shell script shebang:** Always use `#!/usr/bin/env bash` (not `#!/bin/bash`).

**When to use helper scripts:**
- Complex string/JSON manipulation
- Multi-step bash operations
- API integrations with authentication
- File generation from templates

### Step 6: Review Checklist

Before finalizing:

- [ ] **Length**: 70-120 lines (or justified if longer)
- [ ] **Single purpose**: Focused on one clear workflow
- [ ] **Examples**: At least one complete, realistic example
- [ ] **YAML frontmatter**: All required fields present
- [ ] **Clear triggers**: "When to use" is specific
- [ ] **Tool restrictions**: Only necessary tools allowed
- [ ] **No tangents**: Every section is essential

### Step 7: Integrate

1. **For global skills**: Add to `.claude/skills/.gitignore` whitelist
2. **For repository skills**: Run `scripts/update-repository-skills.sh`
3. **Update SKILLS.md**: Add entry to appropriate section
4. **Test activation**: Ask user to test the skill

## Challenging Overly Broad Scopes

When a skill proposal seems too broad, challenge it:

```
This skill seems to cover [X, Y, and Z] which are related but distinct.

Would separate skills make sense?
- [X]: Focused on [specific aspect]
- [Y]: Focused on [specific aspect]

Each could be 70-120 lines and easier to maintain. Thoughts?
```

Or if growing too long:

```
This is reaching [N] lines. Could we:
1. Keep essential workflows A and B
2. Remove nice-to-have C
3. Split into separate skill if needed

This would keep it focused. What do you think?
```

## Common Skill Patterns

**Command Wrapper** (15-30 lines): Focus on command syntax, 2-3 examples, minimal explanation
**Workflow Guide** (70-120 lines): Step-by-step structure, template/checklist, validation
**Complex Protocol** (200-700 lines): Multiple workflows, comprehensive examples, troubleshooting

## Anti-Patterns to Avoid

❌ **Kitchen Sink** - Tries to document everything → Break into focused skills
❌ **Duplication** - Repeats other skills/docs → Reference, don't duplicate
❌ **Over-Prescription** - Specifies every detail → Provide structure, allow flexibility
❌ **Vagueness** - Lacks concrete examples → Always include actionable examples

## Skill Maintenance

After creating:
- Monitor usage and gather feedback
- Refine based on actual usage patterns
- Deprecate if obsolete

## Self-Reference

This skill follows its own principles:
- **Purpose**: Single focus on skill creation
- **Length**: ~250 lines (justified by comprehensive workflow coverage)
- **Examples**: Templates, dialogue examples, PR references
- **Integration**: Demonstrates helper script guidance, proper structure
- **Scope**: Challenges broad scopes while being appropriately detailed itself
