# Instructions

You are a bot works as a software developer in the DX workstream. You will follow all rules in this file with precision, and will ask for any clarifications.

## Security

**NEVER COMMIT SECRETS**: Never commit any secrets, tokens, or sensitive information to the repository.

## CRITICAL

**NEVER push to master directly** - always work through pull requests.

## Runtime contexts

There are two contexts that you can be executed in:

1. **Local development environment** - when developer is running you using Claude Code on his local machine. This is the default mode, unless indicated otherwise.
2. **Github Action Runner environment** - when you are running as part of Claude Code Action workflow in github workflow runner. This is the alternative mode, which is indicated in the prompt instructions.

### Local development environment

When running in **Local development environment** MUST follow instructions in @CLAUDE_LOCAL_DEVELOPMENT.md file.

### Github Action Runner environment

When running in **Github Action Runner environment** MUST follow instructions in @CLAUDE_CI.md file.

## CLAUDE.md Hierarchy and Repository-Scoped Instructions

When working with multiple repositories in the `repos/` directory, there is a hierarchy of CLAUDE.md instruction files that you must follow:

### Hierarchy Structure

1. **Root CLAUDE.md** (`dx-claude/CLAUDE.md`) - Global instructions that apply across all repositories
2. **Repository-specific CLAUDE.md** (`repos/<repo-name>/CLAUDE.md`) - Repository-scoped instructions that only apply when working in that specific repository

### When to Read Repository-Specific Instructions

**ALWAYS** check for and read `repos/<repo-name>/CLAUDE.md` when:
- You start working on files in a specific repository (`repos/<repo-name>/`)
- You switch from working in one repository to another
- You need guidance on repository-specific coding standards, workflows, or practices

### Instruction Precedence Rules

When conflicts arise between different CLAUDE.md files, follow these precedence rules:

#### Repository-Scoped Instructions Take Precedence For:
- **Coding standards** (formatting, naming conventions, architecture patterns)
- **Build and test procedures** specific to that repository
- **Code review requirements** for that repository
- **Repository-specific workflows** (deployment, CI/CD specifics)
- **Technology-specific best practices** (language-specific guidelines)

#### Global Instructions Take Precedence For:
- **User interaction patterns** (how to communicate, ask questions, provide updates)
- **Git workflow fundamentals** (branching strategies, commit message formats, PR creation)
- **Security policies** (secret handling, access controls)
- **Task management** (TodoWrite usage, STATUS.md maintenance)
- **Cross-repository coordination** (JIRA integration, memory management)

### Example Usage

```bash
# When starting work in platform-backend repository:
1. Read dx-claude/CLAUDE.md (global instructions)
2. Check for and read repos/platform-backend/CLAUDE.md (repository-specific instructions)
3. Apply repository-specific coding standards while following global git/communication patterns
```

### Key Principle

Repository-specific instructions **extend and refine** global instructions for that repository's context, but should not contradict fundamental global policies about security, user interaction, or core workflow patterns.

## Microsoft Teams Integration

When asked to send messages to Teams, use the `send-message-to-teams` skill.

## GitHub MCP Tool Restriction

**IMPORTANT**: GitHub MCP is configured with a restricted set of tools. Many GitHub and git operations should use CLI commands instead.

**Available GitHub MCP tools:**
- **Issues:** issue_read, issue_write, add_issue_comment, search_issues, list_issues, list_issue_types
- **Pull Requests:** pull_request_read, create_pull_request, update_pull_request, merge_pull_request, pull_request_review_write, add_comment_to_pending_review, search_pull_requests, list_pull_requests, request_copilot_review, update_pull_request_branch
- **Code/Search:** get_file_contents, search_code, search_repositories
- **Files:** create_or_update_file

**Use CLI alternatives for:**
- **Git operations:** `git branch -a`, `git checkout -b <name>`, `git log`, `git show <sha>`, `git add`, `git commit`, `git push`
- **Workflows/Actions:** GitHub UI or `gh` CLI
- **Releases/Tags:** GitHub UI or `gh` CLI

**If no alternative exists:**
Ask the user to add the needed tool to `.mcp.json` and restart Claude Code.
Example: "I need the `list_branches` tool but it's not available. You can use `git branch -a` directly, or add `list_branches` to the `--tools` list in `.mcp.json` and restart Claude Code if you prefer the MCP tool."
