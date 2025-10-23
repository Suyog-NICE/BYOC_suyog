---
name: "GitHub: PR Comments Reading"
description: "Read and analyze GitHub pull request comments using authenticated GitHub CLI API access"
when_to_use: "When you need to read comments from GitHub pull requests, check for user responses during PR reviews, or analyze PR conversations"
allowed-tools: "Bash(gh api:*), Bash(jq:*)"
---

# GitHub PR Comments Reading Protocol

## Purpose
Reliable method to read GitHub pull request comments using authenticated GitHub CLI API access. This skill covers both general PR comments and review-specific comments.

## Core Commands

### 1. General PR Comments (Issue-Style Comments)
```bash
gh api repos/{owner}/{repo}/pulls/{pull_number}/comments
```

### 2. Review Comments (Code-Specific Comments)
```bash
gh api repos/{owner}/{repo}/pulls/{pull_number}/reviews/{review_id}/comments
```

### 3. All PR Conversations (Combined)
```bash
gh api repos/{owner}/{repo}/pulls/{pull_number}/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body, type: "general"}'
```

## Comment Types in Pull Requests

### General Comments
- Posted on the PR conversation tab
- Similar to issue comments
- Not tied to specific code lines
- Retrieved with `/pulls/{number}/comments`

### Review Comments
- Posted during code review
- Tied to specific lines of code
- Part of a formal review
- Retrieved with `/pulls/{number}/reviews` or specific review endpoints

## Command Variations

### 1. Get All General Comments (Formatted)
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

### 2. Get PR Reviews with Comments
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | {id: .id, author: .user.login, state: .state, body: .body, submitted_at: .submitted_at}'
```

### 3. Filter by Author (Exclude Bots)
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[] | select(.user.login != "dx-claude[bot]") | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

### 4. Filter by Timestamp (After Specific Time)
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[] | select(.created_at > "2025-10-23T17:00:00Z") | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

### 5. Count Comments
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq 'length'
```

### 6. Get Latest Comment
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[-1] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

### 7. Get Review Comments for Specific Review
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews/123456/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body, path: .path, line: .line}'
```

## Authentication

**Automatic in GitHub Actions**: The `gh` command uses the GitHub App token automatically when running in GitHub Actions CI environment.

**Local Development**: Requires `gh auth login` or `GITHUB_TOKEN` environment variable.

## Use Cases

### 1. Interactive Pattern - Check for User Responses
```bash
# Store initial comment count
INITIAL_COUNT=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq 'length')

# After waiting period, check for new comments
CURRENT_COUNT=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq 'length')

if [ $CURRENT_COUNT -gt $INITIAL_COUNT ]; then
    echo "New comments detected!"
    # Get new comments
    gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq ".[$INITIAL_COUNT:] | .[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}"
fi
```

### 2. PR Review Analysis - Get All Feedback
```bash
# Get all review comments with file context
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | select(.state == "CHANGES_REQUESTED") | {author: .user.login, body: .body, submitted_at: .submitted_at}'
```

### 3. Monitor for Approval/Changes Requested
```bash
# Check review states
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | {author: .user.login, state: .state, submitted_at: .submitted_at}'
```

### 4. Combined Comments and Reviews
```bash
# Get both general comments and review summaries
echo "=== General Comments ==="
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[] | {type: "comment", author: .user.login, created_at: .created_at, body: .body}'

echo "=== Reviews ==="
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | {type: "review", author: .user.login, state: .state, submitted_at: .submitted_at, body: .body}'
```

## Advanced Filtering

### 1. Get Unresolved Review Comments
```bash
# Note: GitHub API doesn't directly show resolution status in basic calls
# This gets all review comments - resolution status requires additional calls
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | select(.state == "CHANGES_REQUESTED")'
```

### 2. Filter by Review State
```bash
# Get approved reviews only
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | select(.state == "APPROVED") | {author: .user.login, submitted_at: .submitted_at}'

# Get change requests only
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '.[] | select(.state == "CHANGES_REQUESTED") | {author: .user.login, body: .body, submitted_at: .submitted_at}'
```

### 3. Get Latest Review Per Author
```bash
# Get most recent review from each author
gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq 'group_by(.user.login) | .[] | max_by(.submitted_at) | {author: .user.login, state: .state, submitted_at: .submitted_at}'
```

## Error Handling

### 1. PR Not Found (404)
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/999/comments 2>&1 | grep -q "Not Found"
if [ $? -eq 0 ]; then
    echo "Pull request not found"
fi
```

### 2. No Comments (Empty Array)
```bash
COMMENT_COUNT=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq 'length')
if [ $COMMENT_COUNT -eq 0 ]; then
    echo "No comments found"
fi
```

### 3. Authentication Issues
```bash
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments 2>&1 | grep -q "authentication"
if [ $? -eq 0 ]; then
    echo "Authentication required - run 'gh auth login'"
fi
```

## Best Practices

### 1. Distinguish Comment Types
- Use `/pulls/{number}/comments` for general PR comments
- Use `/pulls/{number}/reviews` for formal reviews
- Consider both when monitoring for user activity

### 2. Handle Bot Comments
- Exclude `dx-claude[bot]` when checking for user activity
- Use `select(.user.login != "bot-name")` filter

### 3. Review State Awareness
- `APPROVED` - Reviewer approved the changes
- `CHANGES_REQUESTED` - Reviewer requested changes
- `COMMENTED` - Reviewer left comments without approval/rejection

### 4. Pagination for Large PRs
```bash
# For PRs with many comments, use pagination
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --paginate --jq '.[] | {id: .id, author: .user.login, created_at: .created_at}'
```

## Integration with CI Environment

### GitHub Actions Context Variables
```bash
# Use environment variables from GitHub Actions
gh api repos/${GITHUB_REPOSITORY}/pulls/${PR_NUMBER}/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
```

### Dynamic Repository Detection
```bash
# Extract owner/repo from git remote
REPO_INFO=$(git remote get-url origin | sed 's/.*github\.com[:/]\([^/]*\)\/\([^./]*\).*/\1\/\2/')
gh api repos/${REPO_INFO}/pulls/42/comments --jq '.[] | {id: .id, author: .user.login, created_at: .created_at, body: .body}'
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
# Limit output for large PR discussions
gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq '.[-10:] | .[] | {id: .id, author: .user.login, created_at: .created_at}' # Last 10 comments only
```

## Performance Notes

- **Token efficient**: Only retrieves comment data, not full PR metadata
- **Fast response**: Direct API call with minimal processing
- **Scalable**: Works with PRs containing hundreds of comments and reviews
- **Reliable**: Uses GitHub's native authentication and rate limiting

## Examples from Real Usage

### Monitor for User Response During PR Review
```bash
# Check if user responded after asking for clarification
QUESTION_TIME="2025-10-23T17:00:00Z"
NEW_COMMENTS=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/comments --jq ".[] | select(.created_at > \"$QUESTION_TIME\" and .user.login != \"dx-claude[bot]\") | {author: .user.login, body: .body}")

if [ -n "$NEW_COMMENTS" ]; then
    echo "User responded to PR:"
    echo "$NEW_COMMENTS"
else
    echo "No user response detected"
fi
```

### Check PR Approval Status
```bash
# Get current approval status
APPROVALS=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '[.[] | select(.state == "APPROVED")] | length')
CHANGE_REQUESTS=$(gh api repos/BrandEmbassy/dx-claude/pulls/42/reviews --jq '[.[] | select(.state == "CHANGES_REQUESTED")] | length')

echo "Approvals: $APPROVALS, Change Requests: $CHANGE_REQUESTS"
```

This skill provides comprehensive GitHub PR comment reading capabilities for all Claude instances, supporting both interactive patterns and PR analysis workflows.