# dx-claude
This repo contains context and settings for using Claude Code for multi-repo DX efforts.

## Setup

1. Install claude-code CLI tool
```sh
npm install -g @anthropic-ai/claude-code
```
2. Follow setup steps at https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/local-environment.md#aws-cli-and-aws-sdk to have your aws config setup correctly
3. Install [aws-vault](https://github.com/99designs/aws-vault) installed and configured with access to `be-eu1` account and ensure you have a tool like [pass](https://www.passwordstore.org/) for secret handling (aws-vault needs one to run)
4. Install [jq](https://stedolan.github.io/jq/) for JSON processing
4. Install [tmux](https://github.com/tmux/tmux/wiki) for terminal multiplexing
5. Copy dist files
```sh
cp .mcp.json.dist .mcp.json
cp .claude/settings.local.json.dist .claude/settings.local.json
```

### Configuring MCP servers

For `github` MCP, you need to fill in `GITHUB_PERSONAL_ACCESS_TOKEN` to your `.mcp.json` file
For `atlassian` MCP, you need to go through browser authentication flow
For `mcp-server-mysql`, you need to have your RDS running and accessible on `localhost:3306` (or update the env variables in `.mcp.json` file)

## Getting started
Start `claude` only with the `SUPERVISOR.md` context:
```sh
./start-supervisor.sh
```

Start `claude` only with the `SUPERVISOR.md` context and instructions to recover session:
```sh
./start-supervisor-and-recover-session.sh
```

## Useful tips
- IMPORTANT - when you are done with the task, use `scripts/remove-task.sh <DE-12345>` to remove the task from tasks directory and clean up git worktrees
- You can ask Claude to update generate a new protocol based on your current session, so that he can perform similar tasks in the future with less guidance needed
- Claude can help you write JIRA stories or break down JIRA epics into separate stories (and create them for you)
- Claude can access confluence, you might expand the [DX Claude knowledge](https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635563049/DX+Claude+Knowledge+Base) when appropriate, just try to keep individual pages relatively small (for token efficiency)
- Likewise, you can ask Claude to help you update CLAUDE.md or SUPERVISOR.md if you see something that can be improved
- Use `/cost` to get current cost of the session (without any discounts applied) to get a rough idea of how much the session costs

### TMux tips

- `ctrl-b :` - start command mode
  - `kill-window` - kill current window
- `ctrl-b n` - go to next window
- `ctrl-b p` - go to previous window

### Protocols

Read more about `protocols` in [protocols/PROTOCOLS.md](protocols/PROTOCOLS.md). Each repository may have its own `protocols` directory with specific protocols for that repository.
