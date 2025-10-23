---
name: "CI Claude: Interactive User Questions Pattern"
description: "Complete protocol for CI Claude to ask users for missing information and wait for responses in GitHub Actions environment"
when_to_use: "When CI Claude needs critical information from users that blocks starting work, within GitHub Actions CI environment"
allowed-tools: "mcp__github__add_issue_comment, Bash(gh api:*), Bash(sleep:*), Bash(jq:*)"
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

# CHECK 1: Look for new comments
# For Issues:
gh api repos/BrandEmbassy/dx-claude/issues/32/comments --jq '.[] | select(.created_at > "2025-10-23T17:00:00Z" and .user.login != "dx-claude[bot]") | {author: .user.login, created_at: .created_at, body: .body}'

# For PRs:
gh api repos/BrandEmbassy/dx-claude/pulls/37/comments --jq '.[] | select(.created_at > "2025-10-23T17:00:00Z" and .user.login != "dx-claude[bot]") | {author: .user.login, created_at: .created_at, body: .body}'

# If user replied: PROCEED IMMEDIATELY (don't complete full cycle)
# If no reply: continue pattern

sleep 100  # Second wait

# CHECK 2: (repeat comment checking with same commands)

sleep 100  # Final wait

# CHECK 3: (repeat comment checking with same commands)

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

### Example 2: Check Pattern Implementation
```bash
# Store question timestamp for filtering
QUESTION_TIME=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Wait and check pattern
sleep 100
NEW_COMMENTS=$(gh api repos/BrandEmbassy/dx-claude/issues/39/comments --jq ".[] | select(.created_at > \"$QUESTION_TIME\" and .user.login != \"dx-claude[bot]\") | {author: .user.login, body: .body}")

if [ -n "$NEW_COMMENTS" ]; then
    echo "User responded! Proceeding immediately..."
    # Post response and continue work
else
    echo "No response yet, continuing wait pattern..."
    sleep 100
    # Repeat check...
fi
```

## Troubleshooting

### Template Not Being Used
- **Problem**: CI Claude creates custom messages instead of using exact template
- **Solution**: This skill should be invoked automatically when critical info is missing
- **Verification**: Check that exact template format appears in GitHub comments

### Wait Pattern Not Followed
- **Problem**: CI Claude skips sleep/check cycles
- **Solution**: Emphasize that this is a MANDATORY pattern, not optional
- **Verification**: Check GitHub Actions logs for three sleep commands and three gh api calls

### Comments Not Being Checked
- **Problem**: CI Claude does sleep but doesn't call gh api between sleeps
- **Solution**: Make comment checking absolutely mandatory with "REQUIRED" labels
- **Verification**: Look for gh api commands in action logs between each sleep

### Wrong MCP Tools Used
- **Problem**: Attempting to use non-existent MCP tools
- **Solution**: Use only the verified tools: gh api for reading, mcp__github__add_issue_comment for posting
- **Verification**: Check that only these tools appear in execution logs

## Integration with Main CI Prompt

This skill should be referenced in GLOBAL_CLAUDE_CI.md Issue Analysis Mode:

```markdown
### Issue Analysis Mode
When triggered on issue creation/comments:
1. **Quickly assess if you can solve it** in <5 turns
2. **If you need critical information**: Use the CI Claude Interactive User Questions Pattern skill
3. **If you can proceed**: Post solution or investigation approach as issue comment
4. **If complex**: Explain limitation and suggest breaking down the task
```

This provides a clean separation of concerns - the main prompt handles high-level flow, this skill handles the specific interactive mechanics.

## Performance Notes

- **Token efficient**: Focused checks rather than full conversation analysis
- **Time bounded**: ~5 minutes total wait time fits within CI constraints
- **Early exit**: Responds immediately when user provides information
- **Reliable**: Uses verified GitHub CLI commands available in CI environment

This skill encapsulates the complete interactive pattern logic, making it reusable and less likely to be misunderstood or skipped by CI Claude.