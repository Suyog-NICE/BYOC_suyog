# Phase 2: Unblock platform-backend

## Goal

Create a PR into platform-backend that tightens the PHP version constraint to PHP_MIN, updates Rector to leverage new language features, and cleans up CI matrices. Then iteratively fix CI until all jobs pass.

## Workflow

Execute the **[Shared Workflow: Unblock a repository](workflow-unblock-repository.md)** with the following inputs:

| Input | Value |
|-------|-------|
| REPO_PATH | `repos/platform-backend` |
| REPO_NAME | `platform-backend` |
| JIRA_TICKET_ID | Same JIRA_TICKET_ID from the skill input |
| PHP_MIN | The target minimum PHP version |

## Completion

**Wait for user to confirm the PR has been merged** before proceeding to the next phase.
