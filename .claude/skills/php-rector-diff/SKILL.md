---
name: "PHP Rector Refactoring"
description: "Performance-optimized Rector refactoring tool using diff commands that only process changed files instead of entire codebase"
when_to_use: "When running Rector refactoring on PHP projects to improve performance by targeting only modified files"
allowed-tools: "Bash"
---

# PHP Rector Diff Commands

Run Rector refactoring only on changed files for faster execution.

## Core Commands

```bash
# Run Rector refactoring on changed files only
composer rector-diff

# Alternative naming in some projects
composer fix-rector
```

## Workflow

After running Rector, use the PHP ECS skill to fix coding standards on the refactored files.