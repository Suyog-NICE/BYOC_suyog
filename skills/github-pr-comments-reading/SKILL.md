---
name: "GitHub: PR Comments Reading"
description: "Read and analyze GitHub pull request comments using authenticated GitHub CLI API access"
when_to_use: "When you need to read comments from GitHub pull requests, check for user responses during PR reviews, or analyze PR conversations"
allowed-tools: "Bash(gh api:*), Bash(jq:*)"
---

# GitHub PR Comments Reading

## Essential Commands (Work on First Attempt)

### 1. Get All PR Comments (Clean Format)
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[] | {author: .user.login, created_at: .created_at, body: .body}'
```

### 2. Get PR Reviews (Approval Status)
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | {author: .user.login, state: .state, body: .body, submitted_at: .submitted_at}'
```

### 3. Check for New User Comments (Interactive Pattern)
```bash
# Get count first, then compare after waiting
INITIAL_COUNT=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq 'length')
# ... after sleep ...
CURRENT_COUNT=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq 'length')
if [ $CURRENT_COUNT -gt $INITIAL_COUNT ]; then
    gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq ".[$INITIAL_COUNT:] | .[] | select(.user.login != \"dx-claude[bot]\") | {author: .user.login, body: .body}"
fi
```

### 4. Get Non-Bot Comments Only
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[] | select(.user.login != "dx-claude[bot]") | {author: .user.login, created_at: .created_at, body: .body}'
```

## Template Usage
Replace `BrandEmbassy/dx-claude/pulls/42` with:
- `${GITHUB_REPOSITORY}/pulls/${PR_NUMBER}` (GitHub Actions)
- `owner/repo/pulls/number` (manual usage)