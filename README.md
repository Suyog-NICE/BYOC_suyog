# dx-claude
This repo contains context and settings for using Claude Code for multi-repo DX efforts.

## Setup

1. Install claude-code CLI tool
```sh
npm install -g @anthropic-ai/claude-code
```
2. Follow setup steps at https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/local-environment.md#aws-cli-and-aws-sdk to have your aws config setup correctly
3. Install [aws-vault](https://github.com/99designs/aws-vault)
4. Install at least one of [Vaulting Backends](https://github.com/99designs/aws-vault?tab=readme-ov-file#vaulting-backends) for `aws-vault` like
   - [pass](https://www.passwordstore.org/)
   - [Gnome Keyring](https://wiki.gnome.org/Projects/GnomeKeyring)
   - [macOS Keychain](https://support.apple.com/en-au/guide/keychain-access/welcome/mac)
5. Add credentials for `nice-identity` profile using `aws-vault add nice-identity`
6. Login to `be-eu1` profile using `aws-vault login be-eu1` (you will be asked for your MFA)
7. Install [jq](https://stedolan.github.io/jq/) for JSON processing
8. Install [tmux](https://github.com/tmux/tmux/wiki) for terminal multiplexing
9. Copy dist files
```sh
cp .mcp.json.dist .mcp.json
cp .claude/settings.local.json.dist .claude/settings.local.json
```

### Cloning repositories that you plan to work with
All repositories that you want Claude to work with need to be cloned to `repos` directory.

Here is a starter pack:
```sh
cd repos
git clone git@github.com:BrandEmbassy/channel-integrations.git
git clone git@github.com:BrandEmbassy/docker.git
git clone git@github.com:BrandEmbassy/infra-ansible.git
git clone git@github.com:BrandEmbassy/infra-ci.git
git clone git@github.com:BrandEmbassy/infra-terraform.git
git clone git@github.com:BrandEmbassy/platform-backend.git
git clone git@github.com:BrandEmbassy/platform-domain-types.git
git clone git@github.com:BrandEmbassy/services-monorepo.git
```

### Configuring MCP servers

#### Github MCP
For `github` MCP, you need to fill in `GITHUB_PERSONAL_ACCESS_TOKEN` to your `.mcp.json` file. You can use fine-grained token configured like this, just include all the repositories that want Claude to work with.
![dx-claude-fine-grained-token.png](docs/dx-claude-fine-grained-token.png)

#### Atlassian MCP
For `atlassian` MCP, you need to go through browser authentication flow. You can initiate it by running `claude`, using `/mcp` command, selecting `atlassian` MCP and following the authentication instructions.

#### MySQL MCP
For `mcp-server-mysql`, you need to have your RDS running and accessible on `localhost:3306` or alternatively update the env variables in `.mcp.json` file.

## Getting started
Of course, you can just start `claude` directly without any context if you just want to play around or perform simple tasks, but if you intend to work on multiple tasks, it's better to start `claude` with `SUPERVISOR.md` context / role, which was specially designed for this purpose.

Start `claude` only with the `SUPERVISOR.md` context:
```sh
./start-supervisor.sh
```

Start `claude` only with the `SUPERVISOR.md` context and instructions to recover session:
```sh
./start-supervisor-and-recover-session.sh
```

## Common pitfalls
If your are on Mac OS and you get `Error: Raw mode is not supported on the current process.stdin` you probably have some wrappers interfering with the command itself, or you are trying to pipe in some input into `claude`, ie `echo "Say hello!" | claude`.

Add this to your `~/.tmux.conf`  to make `tmux` start new shells without any wrappers using `zsh -f`
```
# use your actual zsh path (check with: command -v zsh)
set -g default-shell /bin/zsh
set -g default-command '/bin/zsh -f'
```

## Useful tips
- IMPORTANT - when you are done with the task, use `scripts/remove-task.sh <DE-12345>` to remove the task from tasks directory and clean up git worktrees
- You can ask Claude to update generate a new protocol based on your current session, so that he can perform similar tasks in the future with less guidance needed
- Claude can help you write JIRA stories or break down JIRA epics into separate stories (and create them for you)
- Claude can access confluence, you might expand the [DX Claude knowledge](https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635563049/DX+Claude+Knowledge+Base) when appropriate, just try to keep individual pages relatively small (for token efficiency)
- Likewise, you can ask Claude to help you update CLAUDE.md or SUPERVISOR.md if you see something that can be improved
- You can ask Claude to review comments in the PR it has prepared and work in the suggested changes, if they are sound
- Use `/cost` to get current cost of the session (without any discounts applied) to get a rough idea of how much the session costs

### TMux tips

- `ctrl-b :` - start command mode
  - `kill-window` - kill current window
- `ctrl-b n` - go to next window
- `ctrl-b p` - go to previous window

### Protocols

Read more about `protocols` in [protocols/PROTOCOLS.md](protocols/PROTOCOLS.md). Each repository may have its own `protocols` directory with specific protocols for that repository.
