---
name: "GitHub: Issue Comments Reading"
description: "Read and analyze GitHub issue comments using authenticated GitHub CLI API access"
when_to_use: "When you need to read comments from GitHub issues, check for user responses, or analyze issue conversations"
allowed-tools: "Bash(gh api:*), Bash(jq:*)"
---

# GitHub Issue Comments Reading

## Essential Commands (Work on First Attempt)

### 1. Get All Comments (Clean Format)
```bash
gh api repos/BrandEmbassy/dx-claude/issues/<ISSUE_NUMBER>/comments | jq '.[] | {author: .user.login, created_at: .created_at, body: .body}'
```

### 2. Get Non-Bot Comments Only
```bash
gh api repos/BrandEmbassy/dx-claude/issues/<ISSUE_NUMBER>/comments | jq '.[] | select(.user.login == "dx-claude[bot]" | not) | {author: .user.login, created_at: .created_at, body: .body}'
```

## Why `| not` Instead of `!=`?

**Claude Bash runner limitation**: The standard jq syntax `select(.user.login != "dx-claude[bot]")` fails because Claude auto-escapes `!` to `\!`, breaking jq parsing.

✅ **Works in Claude**: `select(.user.login == "dx-claude[bot]" | not)`
❌ **Fails in Claude**: `select(.user.login != "dx-claude[bot]")`

For complete details, see the `jq-claude-bash-limitations` skill.
