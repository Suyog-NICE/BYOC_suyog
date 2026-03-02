---
name: "GitHub: Issue Comment Count"
description: "Get comment counts for GitHub issues - essential for interactive patterns and monitoring new responses"
when_to_use: "When implementing interactive wait patterns that need to detect if new comments have been posted"
allowed-tools: "Bash(gh api:*), Bash(jq:*)"
---

# GitHub Issue Comment Count

## Essential Commands (Work on First Attempt)

### 1. Get Total Comment Count
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments | jq 'length'
```

## Integration with Interactive Pattern

This skill is designed to work with:
- **`ci-claude-interactive-pattern`** - for the wait/check cycle
- **`github-issue-comments-reading`** - for fetching actual comment content
