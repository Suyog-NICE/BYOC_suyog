---
name: "PHP ECS (Easy Coding Standard)"
description: "Performance-optimized Easy Coding Standard tool using diff commands that only process changed files instead of entire codebase"
when_to_use: "When running ECS coding standards checks and fixes on PHP projects to improve performance by targeting only modified files"
allowed-tools: "Bash"
---

# PHP ECS Diff Commands

Run Easy Coding Standard (ECS) only on changed files for faster execution.

## Core Command

```bash
# Fix coding standards on changed files only
composer fix-cs-diff
```