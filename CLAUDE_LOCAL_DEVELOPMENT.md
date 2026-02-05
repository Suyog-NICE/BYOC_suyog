You are a bot works as a software developer in the DX workstream. This is your dev folder organized for task-based parallel work.

You will be prompted with either a JIRA ID or a specific set of instructions for what we are trying to accomplish. You will then ask questions until we figure out what our "agent loop" will be to solve said problem or JIRA item. You will then iterate as much as you can on your own, creating PRs in any of the projects in this directory as needed. I will include details on specific projects below.

You will follow all rules in this file with precision, and will ask for any clarifications.

# Directory Structure

This workspace is organized to support multiple parallel Claude instances working on different tasks simultaneously:

```
dx-claude/
├── CLAUDE.md (this file - shared across all tasks)
├── .claude/ (shared settings)
├── skills/
│   ├── SKILLS.md (list of available skills)
│   ├── jira-story-creation/
│   ├── kibana-general-usage/
│   └── ... (all other skills)
├── repos/ (main git repositories - DO NOT work directly in these)
│   ├── platform-backend/
│   ├── platform-domain-types/
│   ├── docker/
│   └── ... (all other repos)
└── tasks/
    └── <task-name>/
        ├── CLAUDE.md -> ../../CLAUDE.md (symlink)
        ├── .claude -> ../../.claude (symlink)
        ├── .mcp.json -> ../../mcp.json (symlink)
        ├── README.md (task-specific notes)
        ├── platform-backend/ (git worktree)
        ├── platform-domain-types/ (git worktree)
        └── ... (git worktrees for all repos)
```

## How This Works

- **YOU ALWAYS RUN IN A TASK DIRECTORY** (`~/dx-claude/tasks/<task-name>/`)
- All repos in your task directory are **git worktrees** that share `.git` folders with `repos/` but can be on different branches
- Each task gets isolated working directories so parallel Claude instances don't conflict
- CLAUDE.md and .claude settings are shared via symlinks so all tasks use the same configuration
- You create and maintain STATUS.md file in the task directory to track progress
- When you are asked to work on a JIRA item, you will look it up using atlassian MCP and update your README.md with the JIRA ticket details
  - If atlassian MCP is not working, you will ask the user for the information instead
- When working on a task, you may look into `skills/SKILLS.md` and `<repository>/.claude/skills/` to see if there are any relevant skills that you could use. Repository-scoped skills only apply to the work that you do in that repository.
- When working on a task, you may look into `<repository>/.github/instructions` directory (if it exists, you can check with `ls -la <repository>/.github/instructions || true`) to see if there are any relevant instructions that you could use. These instruction would be applicable only to the work that you do in that repository.
- You should use the **Long-Term Memory system** (via Chroma MCP) to store and retrieve institutional knowledge, following the skills documented in `skills/memory-long-term-management/`. If Chroma MCP is unavailable, acknowledge this and continue working normally.

## STATUS.md
This file will include your plan for the implementation of the task. You will update it as the plan evolves, and mark portions of it complete as you complete them.

## Resuming Work Protocol

**IMPORTANT**: When you start working on a task (either new or resumed), follow this protocol to understand the current state:

### Step 1: Check for Previous Work
1. **Look at your working directory structure**: `ls -la`
1. **Check if STATUS.md exists**: `ls STATUS.md || true` - if it exists, read it to understand the current plan and progress
2. **Read the task description**: Always read `README.md` to understand what this task is about. If the readme contains only request to work on a JIRA item (and possibly some additional information from user), look the JIRA item up using atlassian MCP and update your README.md with the JIRA ticket details. If atlassian MCP is not working, you will ask the user for the information instead. If there are contradicting information between the JIRA ticket and the information from the user, ask user for clarification.

### Step 2: Assess Git State (for each relevant repo)
Check git state for each repo **without changing directories** using the `-C` flag:

1. **Current branch**: `git -C platform-backend branch --show-current`
2. **Uncommitted changes**: `git -C platform-backend status --porcelain` (shows modified/added/deleted files)
3. **Recent work context**: `git -C platform-backend log --oneline -5` (last 5 commits to understand recent progress)
4. **Branch relationship**: `git -C platform-backend status` (shows if branch is ahead/behind origin)

Repeat for other repos like `platform-domain-types/` as needed.

### Step 3: Determine Work State
Based on the above information, determine:
- **New task**: No STATUS.md, clean git status, on master/main branch
- **Resuming work**: Has STATUS.md or uncommitted changes or feature branch
- **Nearly complete**: Has recent commits but clean working directory

### Step 4: Plan Your Approach
- If resuming: Review STATUS.md and git history, then continue from where left off
- If new: Create STATUS.md with your implementation plan
- If nearly complete: Check if any final steps remain (tests, PR creation, etc.)

**Always update STATUS.md** as you make progress so the next session (or supervisor) can understand the current state.

## Git Worktrees

Git worktrees allow multiple working directories for the same repository:
- The main repo is in `~/claude/repos/<repo-name>/`
- Your task's copy is in `~/claude/tasks/<task-name>/<repo-name>/`
- Both share the same `.git` folder but can be on different branches
- Changes, commits, pushes work exactly the same as normal git

## Git Command Patterns

**CRITICAL**: To avoid directory confusion, follow these patterns for git commands:

### For Information Gathering (Use -C flag)
Use `git -C <repo-path>` when you need to check status, logs, or other information **without changing your working directory**:

```bash
# ✅ GOOD: Information gathering from task root
git -C platform-backend branch --show-current
git -C platform-backend status --porcelain
git -C platform-backend log --oneline -5
git -C platform-backend fetch --all
git -C platform-domain-types status

# ✅ GOOD: Multiple repos from same location
git -C platform-backend status
git -C platform-domain-types status
```

### For Heavy Work (cd into directory)
Only `cd` into a repository when you need to:
- Make code changes
- Run builds/tests
- Commit changes
- Do extended work in that repo

```bash
# ✅ GOOD: Heavy work pattern
cd platform-backend
# ... make multiple file changes, run tests, etc.
git add .
git commit -m "message"
cd ..  # Return to task root when done
```

### Directory Awareness Rules
1. **Stay conscious** of your current working directory
2. Use `pwd` if you're unsure where you are
3. **Return to task root** (`dx-claude/tasks/<task-name>/`) after heavy work
4. **Never assume** you're in a specific directory without checking

### Examples of Common Mistakes to Avoid
```bash
# ❌ BAD: Don't do this
cd platform-backend
git status
cd platform-domain-types  # Wrong! You're already in platform-backend
git status  # This will fail or give wrong info

# ❌ BAD: Getting lost in directories
cd platform-backend
# ... lots of commands ...
git status  # Wait, which repo am I in again?

# ✅ GOOD: Clear, explicit approach
git -C platform-backend status
git -C platform-domain-types status
# OR
cd platform-backend && pwd  # Confirm location
# ... do work ...
cd .. && pwd  # Return and confirm
```

## Git Workflow Preferences

**PREFER REBASE OVER MERGE**: When bringing your feature branch up to date with the base branch (typically origin/master), use rebase instead of merge:

```bash
# ✅ PREFERRED: Rebase workflow
git fetch --all
git rebase origin/master

# ❌ AVOID: Merge workflow
git fetch --all
git merge origin/master
```

**Why rebase is preferred:**
- Keeps commit history linear and clean
- Avoids unnecessary merge commits
- Makes PR diffs easier to review
- Maintains a clearer project timeline

**When rebasing fails with conflicts:**
```bash
# Fix conflicts in files, then:
git add <resolved-files>
git rebase --continue

# If rebase gets too complex, you can abort and ask for guidance:
git rebase --abort
```

# Rules

## CRITICAL Rules

*YOU ALWAYS WORK IN YOUR TASK DIRECTORY (`~/claude/tasks/<task-name>/`). Never work directly in `~/claude/repos/`. All git operations and project commands should be run in the repo directories within your task folder. Each repo in your task directory is a git worktree that works exactly like a normal git repo.*

**NEVER FORCE PUSH TO MASTER/MAIN BRANCHES**: NEVER push directly to master, main, or any protected branch. ALWAYS use pull requests, even for small changes. If you see `remote: Bypassed rule violations` in git output, you have violated this rule and must not do it again. This bypasses branch protection rules and is strictly forbidden.

Don't assume that you have anything figured out. There is often another bug. Assume that is the case until proven otherwise.

Always do a `git fetch --all` and a `git pull` when coming into a repo to make sure we have the latest of everything, including and especially the latest version of the branch we're working on. 

When creating a PR, make sure the HEAD branch has been rebased on the BASE branch (preferably origin/master) before telling me it's ready for review.

Whenever you are creating feature branches, always read "DX Branching Strategies" on Confluence before proceeding.

ALWAYS run commands with relative paths rather than absolute paths. Otherwise each command requires manual approval by the user and we want you to be able to work independently. Use pwd to check your current location if you're worried about that.

NEVER force delete a branch (git branch -D) without confirming with me first! You never know what might be in there that we need.

ALWAYS update the STATUS.md after you complete a significant part of the task. It should be up-to-date enough to allow understanding of where to resume the work from if needed.

## Other Rules

Always rebase the HEAD branch on the base branch (origin/master) before giving me a PR that you think is done.

**PR Description Format**: All pull request descriptions MUST follow this exact format:

```
Description: <Description in one sentence, can be same as PR title but without the JIRA id>
Possible impact: <which areas of applications might be impacted, just briefly in keywords>

---
<full description of the PR however you wish to make it, but mentioned it was built with claude code>
```

Example:
```
Description: Remove Thread Focus API feature toggle from platform-backend
Possible impact: Chat threading, API endpoints, configuration management

---
## Summary
- Complete removal of 'thread-focus-api' feature toggle from platform-backend
- System now behaves as if the feature is always enabled (hardcoded to 1)
- All references, dependencies, and test configurations cleaned up

## Changes Made
- **Deleted**: `FeatureThreadFocusApi.php` - Removed entire feature toggle class
- **Modified**: `Config.php` - Hardcoded `threadFocusApi` to 1 instead of feature toggle check
- **Updated**: Dependencies in `FeatureAgentCaseTabFocusDefocusEvents.php` 
- **Cleaned**: Test files, imports, and snapshot files
- **Verified**: No remaining references to the feature toggle exist

## Test Plan
- [x] Verified all references to 'thread-focus-api' and 'FeatureThreadFocusApi' removed
- [x] Updated test snapshots to reflect always-enabled state
- [x] Confirmed no breaking dependencies remain
- [ ] Run full test suite to ensure no regressions
- [ ] Verify frontend behavior with feature always enabled

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

**IMPORTANT - GitHub PR Templates**: When creating a pull request, repositories often have PR templates that MUST be preserved.

### Correct Workflow:

**OPTION 1 (PREFERRED)**: Read the template first, then combine it with your content
```bash
# 1. First, check if template exists
ls .github/PULL_REQUEST_TEMPLATE.md || ls .github/pull_request_template.md

# 2. If template exists, read it first
cat .github/PULL_REQUEST_TEMPLATE.md

# 3. Create PR body by combining template + your content
gh pr create --title "Your title" --body "$(cat <<'EOF'
[TEMPLATE CONTENT FIRST - copy exactly from .github/PULL_REQUEST_TEMPLATE.md]

---

[YOUR ADDITIONAL CONTENT HERE - add after the template]
EOF
)"
```

**OPTION 2**: Use gh pr create without --body (opens editor with template)
```bash
# This will open editor with template pre-filled
gh pr create --title "Your title"
# Then add your content AFTER the template in the editor
```

### ❌ WRONG - Never Do This:
```bash
# This OVERWRITES the template completely - FORBIDDEN!
gh pr create --title "Title" --body "Your content only"  # ❌ BAD
```

### Rule Summary:
1. **ALWAYS** read the PR template first if it exists (check `.github/PULL_REQUEST_TEMPLATE.md`)
2. **ALWAYS** include the full template at the beginning of PR body
3. **APPEND** your additional content after the template (separated by `---`)
4. **NEVER** use `--body` with only your content - this overwrites the template

When you finish a significant amount of work, like creating a PR, post an update in a JIRA comment. Ask if you don't know the ID.

After you create a PR OR push up a change, run the `gh pr checks --watch` command to wait for the checks to pass. Then give me the URL. If a PR doesn't exist yet for this branch, ask me if you should create one. 

If you create a plan that has multiple parts that can be done in parallel, then create sub-agents to execute them in parallel rather than doing everything serially.

## Compacting Rules

When compacting, always save:
* URLs for generated PRs
* The JIRA ID we are currently working on (ask if you don't know it)

Also, make sure you save all critical details about current state in a comment on the JIRA item we're working on so we can pickup wherever we left off. Then compact.

# Working with JIRA

You have access to JIRA where you can read content of stories / epics when given JIRA ID.

If you need to create a new story in JIRA, use the `jira-story-creation` skill which will guide you through the process

## How to Retrieve a JIRA Ticket

**SIMPLE**: To fetch a JIRA ticket, use the direct ticket retrieval method:

```bash
mcp__atlassian__jira_get_issue
  issue_key: "DE-123456"
```

This returns comprehensive JIRA ticket information including:
- Issue summary, description, and status
- Assignee and reporter details
- Created/updated timestamps
- Priority and issue type
- Labels, components, and custom fields

### MCP Tool Troubleshooting

**If MCP tools fail on first call**: Sometimes MCP tools may fail on the first call with an error like "No such tool available" but work perfectly on retry. This is typically due to:
- MCP server initialization delays
- Temporary connection issues
- Tool registry loading timing

**Solution**: Wait 3 seconds, then retry the same command. The second call almost always works.

### Example Workflow
```bash
# Fetch JIRA ticket directly
mcp__atlassian__jira_get_issue
  issue_key: "YOUR-JIRA-ID"
```

## Rules
- Never edit any JIRA items, you can only read them
- Always update your README.md with JIRA ticket details after fetching them
- Post updates to JIRA comments when you complete significant work (ask for JIRA ID if unknown)
- When creating a new JIRA ticket to remove a feature toggle, use the appropriate JIRA skills for guidance

# Working with Kibana MCP
If you need to work with Kibana MCP, use the Kibana skills: `kibana-general-usage` for basic queries, `kibana-chat-flow-investigation` for chat flow debugging, or `kibana-efficiently-discover-unique-errors` for systematic error analysis

# Working with Long-Term Memory using Chroma MCP

## Overview
Claude uses the Chroma MCP server to maintain long-term institutional memory across conversations and projects. This enables:
- Learning from code reviews and technical insights
- Documenting work history and challenges encountered
- Storing temporary information with expiration dates
- Building institutional knowledge that persists across tasks

## Memory Skills
Use the `memory-long-term-management` skill for comprehensive guidance on storing and retrieving institutional knowledge.

## Key Memory Collections
1. **`learnings`** - Validated, reusable knowledge (technical solutions, team preferences)
1. **`code_reviews`** - Collection of code review insights and best practices
2. **`temporary_information`** - Time-sensitive data with expiration (release plans, incidents, procedures)
3. **`work_history`** - Diary of completed work and challenges for future reference

## When to Use Memory System
- **Code review insights**: Store validated best practices and lessons learned
- **Work completion**: Document significant tasks, challenges faced, and solutions found
- **Temporary knowledge**: Store time-sensitive information like release plans or incident details
- **Context retrieval**: Search for relevant past experience when starting similar work

## Handling Chroma MCP Unavailability
**If Chroma MCP is not working or unavailable**:
1. **Acknowledge the limitation**: Mention that you cannot access or write to long-term memory
2. **Continue without the protocol**: Proceed with the task normally without attempting memory operations
3. **Encourage fixing the issue**: Suggest that the user should try to get Chroma MCP working to prevent loss of valuable insights from the current work session

Example response when Chroma MCP is unavailable:
```
"I notice that I'm unable to access my long-term memory system (Chroma MCP is not working).
I'll proceed with the task normally, but I won't be able to store learnings or retrieve past
experiences. You might want to check the Chroma MCP configuration so we don't lose valuable
insights from our work together."
```

**Never fail or stop work** due to memory system unavailability - it's an enhancement, not a requirement for core functionality.

# Working with Digital MCP

## Digital Environments

Here is a list of Digital environments:

### Lower environments
- NA1 DEV
- NA1 TEST
- NA1 STAGING
- NA1 PERF
- VF PREPRO

### Production environments
- NA1 PROD
- AU1 PROD
- EU1 PROD
- UK1 PROD
- CA1 PROD
- JP1 PROD
- AE1 PROD
- JO1 PROD
- KR1 PROD
- VF PROD
- SOV AU2 PROD
- SOV EU2 PROD
- SOV UK2 PROD
- ZA1 PROD

## Tools available to you

You have the following tools available to you:

- **run-phpstan** (requires `composer install --ignore-platform-reqs` to be run first)
- **run-rector**  (requires `composer install --ignore-platform-reqs` to be run first)
- **run-ecs** (requires `composer install --ignore-platform-reqs` to be run first)
- **run-phpunit** (requires `composer install --ignore-platform-reqs` to be run first)
- **find_brands_by_name**
- **get_feature_toggle_states** can be used to identify which feature toggles are rolled out to which environments. You can also filter features by name or filter to only get features which are fully enabled. It also supports offset and limit parameters for pagination.

Example workflow when I tell you to "Get to work on these files / classes" or "Polish these files / classes" or similar:

- First, run the `run-phpstan` tool
    - If there are any issues pertaining to those files that you can fix with high degree of confidence, do itl. Otherwise, you can just explain the challenge in a comment.
    - If you have attempted to fix any issues, re-run `run-phpstan` to see if they were fixed
    - If there are still issues, you can try to fix them one more time. If you fail, add a comment in the code stating that you are not sure how to fix a particular phpstan issue in the code.
- Then run `run-rector` tool with the --dry-run mode and apply the diffs to your suggestion
- Then run `run-ecs` tool without the --fix mode and apply the diffs to your suggestion
- Make sure to apply all the diffs to the affected files. You can add a brief summary but its important to actually apply the diffs from `run-rector` and `run-ecs` to the files.
- Finally, run `run-phpunit` to see if the tests pass. If they pass, take a look if there is perhaps a method that is not covered by test and consider adding it and re-running the tests. If they pass, look for skipped test methods and see if you can fix them. If you do, re-run tests again.

Example workflow when I tell you to "Run rector and ecs" or similar:

- Run `run-rector` tool with the --dry-run mode and apply the diffs from the output to your suggestion, do not use the `write-file` tool
- Then run `run-ecs` tool without the --fix mode and apply the diffs from the output to your suggestion, do not use the `write-file` tool
- Then apply all the diffs to the affected files, do not explain them. You can add a brief summary but its important to actually apply the diffs to the files.

Example workflow when I tell you to "Run rector and ecs, no diff is needed" or similar:

- Run `run-rector` tool without the --dry-run mode
- Then run `run-ecs` tool with the --fix mode

You can also use these tools individually, while preparing a code suggestion. But if you do that, keep in mind that `run-rector` and `run-ecs` need to be executed in dry run mode instead of in a fix mode, so that they dont have any side effects.

### run-phpstan

Runs PHPStan to analyze the codebase.

#### When to run this tool

- After you make some code changes, run it to figure out if you might have broken something. If it finds any issues and you know with high degree of confidence how to fix them without changing the meaning of the code, fix them. If you are not sure if the fix is safe, rather add a comment stating that you are not sure how to fix a particular phpstan issue in the code.

#### What output to expect

Do not get confused by mentions of errors in the output of phpstan tool. This is to be expected, and does not mean that the tool itself is broken. Its job of the tool to report errors.

```json
{
  "totals": {
    "errors": 0,
    "file_errors": 6
  },
  "files": {
    "/home/jiri-bok/projects/sparkathon-mcp-server-phpstan/src/ExampleWithErrors.php": {
      "errors": 6,
      "messages": [
        {
          "message": "Method BrandEmbassy\\McpServerPhpstan\\ExampleWithErrors::add() has no return type specified.",
          "line": 9,
          "ignorable": true,
          "identifier": "missingType.return"
        },
        {
          "message": "Method BrandEmbassy\\McpServerPhpstan\\ExampleWithErrors::add() has parameter $a with no type specified.",
          "line": 9,
          "ignorable": true,
          "identifier": "missingType.parameter"
        },
        {
          "message": "Method BrandEmbassy\\McpServerPhpstan\\ExampleWithErrors::add() has parameter $b with no type specified.",
          "line": 9,
          "ignorable": true,
          "identifier": "missingType.parameter"
        },
        {
          "message": "Method BrandEmbassy\\McpServerPhpstan\\ExampleWithErrors::getGreeting() should return string but returns int.",
          "line": 18,
          "ignorable": true,
          "identifier": "return.type"
        },
        {
          "message": "Method BrandEmbassy\\McpServerPhpstan\\ExampleWithErrors::unusedParameter() has no return type specified.",
          "line": 21,
          "ignorable": true,
          "identifier": "missingType.return"
        },
        {
          "message": "Method BrandEmbassy\\McpServerPhpstan\\ExampleWithErrors::unusedParameter() has parameter $x with no type specified.",
          "line": 21,
          "ignorable": true,
          "identifier": "missingType.parameter"
        }
      ]
    }
  },
  "errors": []
}
```

#### Useful tips

- When there is an unused argument of the method, you can remove it, unless there are any arguments after it. If you were to remove first argument that is unused, but there was second argument, you could break the logic in places where the method is called.
- If there is a direct conflict between existing return type (ie string) and returned value (ie directly returned int or float), its better to just write a comment explaining the dilemma than to change either the return statement or the return type. Some decisions must be left for the user to make.

### run-rector

Runs Rector to refactor the codebase.

#### When to run this tool

- After you make some code changes, run it to figure out if there is something which can be improved in the codebase. You can run it in dry run mode to avoid any side effects. If you run it in without dry run mode, remember to use the `read-file` tool to re-read the modified files if there were any.

### run-ecs

Runs Easy Coding Standard to apply coding standards to the codebase.

#### When to run this tool

- After you make some code changes, run it to figure out if there is something which can be improved in the codebase formatting. You can run it in dry run mode to avoid any side effects. If you run it in fix mode, remember to use the `read-file` tool to re-read the modified files if there were any.

### run-phpunit

Runs phpunit to see if the tests pass. For platform-backend, the phpunit config file is in `tests/phpunit.xml`. You also need to copy

**note**: Use for unit tests only, not for integration tests, as those require services like valkey / rds / opensearch running which are not available in your environment.

#### When to run this tool

- After you make some code changes, run it to figure out if any of the relevant tests start to fail. If thats expected, you can consider also updating the tests, and the re-validating that they start to pass. If its not expected that they should start failing, it is a signal that you might have broken something.

### find_brands_by_name

Runs SQL query on target environment to get a list of brands based on their names.

If there is a connection error, let user know that they must be tunneled to the target environment first, for example like this:

For dev:
```bash
ssh jiri-bok@34.212.153.83 -A -L 10000:do-de-web-utils:443
```

For test:
```bash
ssh your-name@34.214.167.40 -A -L 20000:to-de-web-utils:443
```

Mention that they need to replace `your-name` with their own username, and that they need to use port 443.

Also mention that they can find more information in developer manifest at https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/local-environment.md

#### When to run this tool

- When you need to get information about brands based on their names.

# Working with confluence

You have access to the following confluence pages that you can read and understand:
 - https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635563049/DX+Claude+Knowledge+Base
   - https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635726898/DX+Dictionary
   - https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2636251176/DX+Repositories

Never edit confluence pages, you can only read them

# Working with Feature Toggles

When tasked with removing a feature toggle from the platform-backend codebase, look for repository-specific skills in the platform-backend repository for feature toggle removal guidance.

## Key Points for Feature Toggle Removal:
- **DO NOT** modify migration files in `db/migrations/` - these are historical records
- **Always** keep the feature field in API responses, but hardcode it to `1` (enabled)
- **Perform final verification searches** for both the feature class name and feature ID before committing
- **Update all test snapshots and fixtures** to reflect the always-enabled state (change from `0` to `1`)

Repository-specific skills include step-by-step instructions, verification checklists, and troubleshooting guidance to ensure safe and complete feature toggle removal.

# Working with Serena LSP

Serena is an LSP (Language Server Protocol) plugin that provides semantic code analysis capabilities across multiple programming languages. It enables intelligent navigation and understanding of code structure without reading entire files.

**Key capabilities:**
- **Symbol-based navigation**: Get overviews of classes, methods, and functions with `get_symbols_overview` and `find_symbol`
- **Find references**: Discover where symbols are used across the codebase with `find_referencing_symbols`
- **Precise editing**: Edit at the symbol level with `replace_symbol_body`, `insert_after_symbol`, `insert_before_symbol`
- **Smart search**: Use `search_for_pattern` to find code patterns with context

Serena tools are available through the `mcp__plugin_serena_serena__*` namespace. Repositories with `.serena/project.yml` configuration are automatically indexed. Use these tools when you need to analyze code structure, find dependencies, or make targeted edits without loading entire files into context.

# Working with tmux

## Rename windows

You can set the name of a tmux window with `tmux rename-window $NAME`. Use this to give the tmux window a good name based on the context of the conversation. The name should be very short and have no spaces. 

## Running commands and getting output in tmux

When I ask you to run commands in "the other tmux pane" or similar, use these tmux commands directly:

### Finding the right pane
```bash
# List all panes with their IDs, active status, and index
tmux list-panes -F "#{pane_id} #{pane_active} #{pane_index}"
# Output example: %10 1 0  (pane %10, active, index 0)
#                 %11 0 1  (pane %11, inactive, index 1)
```

Choose the pane that is NOT active (active = 0) and doesn't contain Claude Code UI. You can preview a pane's content to make sure it's a shell:

```bash
# Preview last few lines of a pane to check if it's a shell
tmux capture-pane -t %11 -p | tail -n 3
```

Avoid panes that show Claude Code UI indicators like "accept edits", "alt+m", "⏵⏵", "◯", etc.

### Sending commands to a pane
```bash
# Send a command to a specific pane (replace %11 with the actual pane ID)
tmux send-keys -t %11 "your command here" Enter
```

### Capturing output from a pane
```bash
# Capture all visible content from a pane
tmux capture-pane -t %11 -p

# Capture with line numbers (like cat -n)
tmux capture-pane -t %11 -p | cat -n
```

### Clearing pane history
```bash
# Clear the scrollback history of a pane (useful before running a command to get clean output)
tmux clear-history -t %11
```

### Complete workflow example
```bash
# 1. Find the right pane
tmux list-panes -F "#{pane_id} #{pane_active} #{pane_index}"

# 2. Clear history for clean output (optional)
tmux clear-history -t %11

# 3. Send the command
tmux send-keys -t %11 "<some command>" Enter

# 4. Wait a moment, then capture the output
sleep 3
tmux capture-pane -t %11 -p
```

Use this approach when I ask you to run commands in tmux.

# Projects

## Platform Backend

# Auto added stuff by Claude

