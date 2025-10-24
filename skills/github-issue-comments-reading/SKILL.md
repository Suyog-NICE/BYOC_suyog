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
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[] | {author: .user.login, created_at: .created_at, body: .body}'
```

### 2. Check for New User Comments (Interactive Pattern)
```bash
# Get count first, then compare after waiting
INITIAL_COUNT=$(gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq 'length')
# ... after sleep ...
CURRENT_COUNT=$(gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq 'length')
if [ $CURRENT_COUNT -gt $INITIAL_COUNT ]; then
    gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq ".[$INITIAL_COUNT:] | .[] | select(.user.login != \"dx-claude[bot]\") | {author: .user.login, body: .body}"
fi
```

### 3. Get Non-Bot Comments Only
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[] | select(.user.login != "dx-claude[bot]") | {author: .user.login, created_at: .created_at, body: .body}'
```

## Template Usage
Replace `BrandEmbassy/dx-claude/issues/39` with:
- `${GITHUB_REPOSITORY}/issues/${ISSUE_NUMBER}` (GitHub Actions)
- `owner/repo/issues/number` (manual usage)