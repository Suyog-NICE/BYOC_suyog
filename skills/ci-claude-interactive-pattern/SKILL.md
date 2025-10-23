---
name: "CI Claude: Interactive User Questions Pattern"
description: "Complete protocol for CI Claude to ask users for missing information and wait for responses in GitHub Actions environment"
when_to_use: "When CI Claude needs critical information from users that blocks starting work, within GitHub Actions CI environment"
allowed-tools: "mcp__github__add_issue_comment, Bash(sleep:*), Skill(github-issue-comments-reading), Skill(github-pr-comments-reading)"
---

# CI Claude Interactive User Questions Pattern

## Purpose
Complete protocol for CI Claude running in GitHub Actions to properly ask users for missing critical information and wait for responses using the standardized template and wait pattern.

## When to Use This Pattern

### 🚨 CRITICAL Information (MUST use this pattern)
Information that **blocks work from starting**:
- "Fix the bug" → What bug? Symptoms? Files affected?
- "Update the config" → Which config? What changes?
- "Deploy the fix" → What fix? Which environment?
- Ambiguous requirements with multiple valid approaches

### 📋 NON-CRITICAL Information (proceed with assumptions)
Information that's **helpful but not blocking**:
- JIRA ticket numbers (use placeholders)
- PR descriptions (draft reasonable content)
- Formatting preferences (use reasonable defaults)
- Additional context that improves quality

## Step-by-Step Protocol

### Step 1: Post Question Using MANDATORY Template

**🚨 MUST use this EXACT format** - do NOT create custom messages:

```markdown
Hi @username! [Brief context about what you're helping with]

**🚨 Critical Information (required to proceed):**
- [List specific critical questions]

**📋 Additional Info (helpful but optional):**
- [List helpful but non-blocking questions]

---
⏰ **Response Timeline:** I'll check **3 times only** at 100s intervals over ~5 minutes

🚨 **Important Notes:**
   • **Don't use @claude in your reply** - this would start a separate Claude instance and create conflicts
   • **Just post the details directly** - I'm actively monitoring this conversation
   • **After 3 checks with no response:** I'll make a decision based on available information
   • **To restart if I miss your response:** Include @claude in a new comment with your details
---
```

**Post this as GitHub comment using:**
```bash
# For Issues
mcp__github__add_issue_comment:
  owner: "BrandEmbassy"
  repo: "dx-claude"
  issue_number: 32
  body: "[template above]"

# For PRs - post as issue comment on the PR
mcp__github__add_issue_comment:
  owner: "BrandEmbassy"
  repo: "dx-claude"
  issue_number: 37  # PR number works for this MCP tool
  body: "[template above]"
```

### Step 2: Implement MANDATORY Wait-and-Check Pattern

**Exact pattern: sleep 100 → CHECK → sleep 100 → CHECK → sleep 100 → CHECK**

```bash
# Wait Pattern Implementation
sleep 100  # First wait (under 2min GitHub Actions timeout)

# CHECK 1: Look for new comments using GitHub comment reading skills
# Use "GitHub: Issue Comments Reading" or "GitHub: PR Comments Reading" skills
# Filter by timestamp after your question and exclude dx-claude[bot] comments

# If user replied: PROCEED IMMEDIATELY (don't complete full cycle)
# If no reply: continue pattern

sleep 100  # Second wait
# CHECK 2: (repeat comment checking)

sleep 100  # Final wait
# CHECK 3: (repeat comment checking)

# POST final decision as GitHub comment (REQUIRED)
```

### Step 3: Handle Response Scenarios

#### Scenario A: Complete Response Received (Any Check)
```bash
# User provided all critical information
mcp__github__add_issue_comment:
  body: "Perfect! Got all the details I need. Starting implementation now..."
# PROCEED IMMEDIATELY - don't complete remaining sleep cycles
```

#### Scenario B: Partial Response (Critical Only)
```bash
# User provided critical info but not optional details
mcp__github__add_issue_comment:
  body: "Thanks! I have enough critical info to proceed. Using reasonable defaults for optional details..."
```

#### Scenario C: No Response - Critical Missing
```bash
# After all 3 checks, no user response
mcp__github__add_issue_comment:
  body: "No response after ~5 minutes. Cannot proceed without critical details. Please reply with:
- [List the specific missing critical info]

Include @claude in your reply to restart assistance."
# STOP WORK - cannot proceed
```

#### Scenario D: No Response - Non-Critical Missing
```bash
# After all 3 checks, only optional info missing
mcp__github__add_issue_comment:
  body: "No response, but I have enough context to proceed. Using these assumptions:
- [List assumptions being made]

If any assumptions are wrong, just let me know and I'll adjust!"
# PROCEED with reasonable assumptions
```

## Critical Implementation Rules

### 🚨 Absolute Requirements

1. **DO NOT skip comment checks** - Pattern is sleep → CHECK → sleep → CHECK → sleep → CHECK
2. **Final decision MUST be GitHub comment** - Never end with action log only
3. **Use exact template format** - No custom timing messages
4. **Early exit on user response** - Don't complete full cycle if user replies
5. **Filter bot comments** - Use `select(.user.login != "dx-claude[bot]")`
6. **Use timestamp filtering** - Only check comments after your question time

### Authentication & Environment

- **GitHub CLI**: Automatically authenticated in GitHub Actions via GitHub App token
- **jq availability**: Ensured by GitHub Actions workflow
- **Context variables**: Use `${GITHUB_REPOSITORY}`, `${ISSUE_NUMBER}`, `${PR_NUMBER}` from environment

## Examples

### Example 1: Complete Template Usage
```markdown
Hi @dorrogeray! I'm ready to help fix the API timeout issue you mentioned.

**🚨 Critical Information (required to proceed):**
- Which API is timing out? (payment, user, notification, etc.)
- What's the current timeout value?
- What should the new timeout value be?

**📋 Additional Info (helpful but optional):**
- JIRA ticket number for tracking?
- Which environment is affected? (dev/test/prod)
- Any specific error messages or logs?

---
⏰ **Response Timeline:** I'll check **3 times only** at 100s intervals over ~5 minutes

🚨 **Important Notes:**
   • **Don't use @claude in your reply** - this would start a separate Claude instance and create conflicts
   • **Just post the details directly** - I'm actively monitoring this conversation
   • **After 3 checks with no response:** I'll make a decision based on available information
   • **To restart if I miss your response:** Include @claude in a new comment with your details
---
```

## Comment Checking Implementation

Use the dedicated GitHub comment reading skills for reliable comment monitoring:

- **For Issues**: Use "GitHub: Issue Comments Reading" skill
- **For PRs**: Use "GitHub: PR Comments Reading" skill

Both skills provide timestamp filtering and bot comment exclusion needed for the wait pattern.