---
name: "Quick Fix"
description: "Quickly fix common linting and formatting issues in code files using phpstan, rector, and ecs"
when_to_use: "When user requests fixing code quality issues or running linters with /quick-fix command"
allowed-tools: "Read, Edit, Bash, mcp__digital__run_phpstan, mcp__digital__run_rector, mcp__digital__run_ecs"
---

# Quick Fix Skill

## Purpose
Automatically fix common code issues like unused imports, formatting problems, and simple linting errors.

## Instructions

When invoked with file path(s), perform these fixes:

1. Read the specified file(s)
2. Identify and fix:
   - Unused imports
   - Missing semicolons (if applicable)
   - Inconsistent indentation
   - Trailing whitespace
   - Missing newline at end of file
3. Apply fixes using the Edit tool
4. Report what was fixed

## Output Format

```
Fixed [filename]:
✓ Removed 3 unused imports
✓ Fixed indentation (2 lines)
✓ Added newline at EOF
```

## Rules

- Only fix obvious issues, don't refactor logic
- Preserve original code style preferences
- If unsure, ask the user first
