---
name: "GitHub: Pull Request Review by Jira Ticket"
description: "AI agent that reviews Jira tickets and associated Pull Requests where the user is a reviewer, ensuring alignment with task requirements"
when_to_use: "When you need to review Jira tickets and their related PRs to verify implementation matches requirements"
allowed-tools: "mcp__atlassian__getAccessibleAtlassianResources, mcp__atlassian__getJiraIssue, mcp__atlassian__addCommentToJiraIssue, mcp__atlassian__editJiraIssue, mcp__github__search_pull_requests, mcp__github__pull_request_read, mcp__github__pull_request_review_write, mcp__github__add_comment_to_pending_review, mcp__github__pull_request_review_write, mcp__github__add_issue_comment, mcp__github__search_code, mcp__github__get_file_contents"
---

# GitHub Pull Request Review by Jira Ticket

## Purpose
Reviews Jira tickets and related Pull Requests (PRs) where the current user is assigned as a reviewer, to verify that all implemented changes match the task requirements.

## Essential Workflow

### 1. Access and Validate Jira Ticket
- Open the Jira ticket by ticket ID
- Read task description, acceptance criteria, notes, and comments
- **Validate content clarity before proceeding**:
  - Check if description contains "TBD", is vague, or open to multiple interpretations
  - Identify any requirements that could be implemented in multiple ways
  - Look for ambiguous acceptance criteria or unclear implementation details
- **Stop and clarify if needed**:
  - If content is unclear, halt the review process immediately
  - Ask user specific clarifying questions about unclear requirements
  - **Propose JIRA updates**: Summarize what changes you want to make to the JIRA ticket and get user approval before updating
- **Only proceed with PR review after JIRA content is validated and clarified**

### 2. Find Related PRs (Where User is Reviewer)
- Filter only PRs where current user is assigned as reviewer
- Check if repository has `.github/copilot-instructions.md` and read it to understand repository-specific guidelines
- Each production environment must have its own separate PR - one PR per production environment only (no multi-environment PRs allowed)

### 3. Verify Alignment with Requirements
- Compare PR changes (diffs, commits, descriptions) against Jira acceptance criteria
- Identify missing requirements or discrepancies
- Flag unclear implementation details
- PR doesn't need to cover entire Jira issue - it's acceptable if it implements only part of the ticket

### 4. Produce Summary Report
**Output Format:**
- **Jira Ticket**: [ID] - [Short Title]
- **Associated PRs**: List of PRs where user is reviewer
- **Summary**: 3-5 sentences describing changes
- **Compliance**: Status with ticket requirements

### 5. PR Action Process
**If changes align with Jira requirements:**
- Ask user if they want to approve the PRs
- If agreed, optionally ask for approval message (approval can be done without comment)
- Proceed to approve with or without the message

**If changes don't align with requirements:**
- Prompt user and suggest what comment to write to the PRs
- Explain the specific issues or missing requirements found
