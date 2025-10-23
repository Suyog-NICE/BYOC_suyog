---
name: "GitHub: Issue Comments Reading"
description: "Read and analyze GitHub issue comments using authenticated GitHub CLI API access"
when_to_use: "When you need to read comments from GitHub issues, check for user responses, or analyze issue conversations"
allowed-tools: "Bash(gh api:*), Bash(jq:*)"
---

# GitHub Issue Comments Reading Protocol

## Purpose
Reliable method to read GitHub issue comments using authenticated GitHub CLI API access. This skill provides the foundation for interactive patterns, comment monitoring, and issue analysis.

## Core Command

### Basic Comment Retrieval
```bash
gh api repos/{owner}/{repo}/issues/{issue_number}/comments
```

### Formatted with jq (Recommended)
```bash
gh api repos/{owner}/{repo}/issues/{issue_number}/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

## Command Variations

### 1. Get All Comments (Full Data)
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments
```
**Returns**: Full GitHub API response with all comment metadata

### 2. Get Essential Fields Only
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```
**Returns**: Clean format with essential fields for analysis

### 3. Filter by Author
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[] | select(.user.login != "dx-claude[bot]") | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```
**Returns**: Comments excluding bot comments

### 4. Filter by Timestamp (After Specific Time)
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[] | select(.created_at > "2025-10-23T17:00:00Z") | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```
**Returns**: Comments created after specified timestamp

### 5. Count Comments Only
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq 'length'
```
**Returns**: Total number of comments

### 6. Get Latest Comment
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[-1] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```
**Returns**: Most recent comment

## Authentication

**Automatic in GitHub Actions**: The `gh` command uses the GitHub App token automatically when running in GitHub Actions CI environment.

**Local Development**: Requires `gh auth login` or `GITHUB_TOKEN` environment variable.

## Use Cases

### 1. Interactive Pattern - Check for User Responses
```bash
# Store initial comment count
INITIAL_COUNT=$(gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq 'length')

# After waiting period, check for new comments
CURRENT_COUNT=$(gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq 'length')

if [ $CURRENT_COUNT -gt $INITIAL_COUNT ]; then
    echo "New comments detected!"
    # Get new comments
    gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq ".[$INITIAL_COUNT:] | .[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}"
fi
```

### 2. Issue Analysis - Get Conversation History
```bash
# Get complete conversation excluding bot comments
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[] | select(.user.login != "dx-claude[bot]") | {author: .user.login, created_at: .created_at, body: .body}'
```

### 3. Monitor for Specific User Activity
```bash
# Check if specific user has commented
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[] | select(.user.login == "dorrogeray") | {id: .id, created_at: .created_at, body: .body}'
```

## Error Handling

### 1. Issue Not Found (404)
```bash
gh api repos/BrandEmbassy/dx-claude/issues/999/comments 2>&1 | grep -q "Not Found"
if [ $? -eq 0 ]; then
    echo "Issue not found"
fi
```

### 2. No Comments (Empty Array)
```bash
COMMENT_COUNT=$(gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq 'length')
if [ $COMMENT_COUNT -eq 0 ]; then
    echo "No comments found"
fi
```

### 3. Authentication Issues
```bash
gh api repos/BrandEmbassy/dx-claude/issues/39/comments 2>&1 | grep -q "authentication"
if [ $? -eq 0 ]; then
    echo "Authentication required - run 'gh auth login'"
fi
```

## Best Practices

### 1. Always Use jq for Filtering
- Raw output can be overwhelming
- Filter early to reduce token usage
- Extract only needed fields

### 2. Handle Bot Comments
- Exclude `dx-claude[bot]` when checking for user activity
- Use `select(.user.login != "bot-name")` filter

### 3. Timestamp Filtering for Efficiency
- When monitoring for new comments, filter by timestamp
- Use ISO 8601 format: `"2025-10-23T17:00:00Z"`

### 4. Pagination for Large Issues
```bash
# For issues with many comments, use pagination
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --paginate --jq '.[] | {id: .id, author: .user.login, created_at: .created_at}'
```

## Integration with CI Environment

### GitHub Actions Context Variables
```bash
# Use environment variables from GitHub Actions
gh api repos/${GITHUB_REPOSITORY}/issues/${ISSUE_NUMBER}/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

### Dynamic Repository Detection
```bash
# Extract owner/repo from git remote
REPO_INFO=$(git remote get-url origin | sed 's/.*github\.com[:/]\([^/]*\)\/\([^./]*\).*/\1\/\2/')
gh api repos/${REPO_INFO}/issues/39/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

## Troubleshooting

### 1. jq Not Available
```bash
# Install jq if missing (GitHub Actions)
sudo apt-get update && sudo apt-get install -y jq
```

### 2. Rate Limiting
```bash
# Check rate limit status
gh api rate_limit --jq '.rate.remaining'
```

### 3. Large Output Handling
```bash
# Limit output for large comment threads
gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq '.[-5:] | .[] | {id: .id, author: .user.login, created_at: .created_at}' # Last 5 comments only
```

## Performance Notes

- **Token efficient**: Only retrieves comment data, not full issue metadata
- **Fast response**: Direct API call with minimal processing
- **Scalable**: Works with issues containing hundreds of comments
- **Reliable**: Uses GitHub's native authentication and rate limiting

## Examples from Real Usage

```bash
# Example: Check if user responded after 5 minutes
QUESTION_TIME="2025-10-23T17:00:00Z"
NEW_COMMENTS=$(gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq ".[] | select(.created_at > \"$QUESTION_TIME\" and .user.login != \"dx-claude[bot]\") | {author: .user.login, body: .body}")

if [ -n "$NEW_COMMENTS" ]; then
    echo "User responded:"
    echo "$NEW_COMMENTS"
else
    echo "No user response detected"
fi
```

This skill provides the foundation for reliable GitHub issue comment reading across all Claude instances.