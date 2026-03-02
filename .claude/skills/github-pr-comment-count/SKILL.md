---
name: "GitHub: PR Comment Count"
description: "Get comment counts for GitHub pull requests - essential for interactive patterns and monitoring new responses"
when_to_use: "When implementing interactive wait patterns that need to detect if new PR comments have been posted"
allowed-tools: "Bash(gh api:*), Bash(jq:*)"
---

# GitHub PR Comment Count

## Essential Commands (Work on First Attempt)

### 1. Get Total PR Comment Count
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/<PR_NUMBER>/comments | jq 'length'
```

### 2. Get Total PR Review Count
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/<PR_NUMBER>/reviews | jq 'length'
```

## Integration with Interactive Pattern

This skill is designed to work with:
- **`ci-claude-interactive-pattern`** - for the wait/check cycle
- **`github-pr-comments-reading`** - for fetching actual comment content
