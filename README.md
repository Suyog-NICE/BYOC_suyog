# dx-claude
This repo contains context and settings for using Claude Code for multi-repo DX efforts.

## Quick Start

To automatically install most prerequisites (Ubuntu and macOS):
```sh
./scripts/setup/install-prerequisites.sh
```
This installs Claude Code, aws-cli, aws-vault, Docker, jq, tmux, gh, uv, mcp-proxy, and platform-specific tools. After running, continue with the manual configuration steps below.

## 🚨 Migrating from AWS Bedrock to Anthropic Enterprise

> **If you received an email titled "Welcome to Anthropic Claude Enterprise Access" — switch NOW.** Company policy requires local developers to use Anthropic Enterprise instead of AWS Bedrock.

### Who needs to migrate

Anyone who previously configured dx-claude to use AWS Bedrock (i.e. your `.claude/settings.local.json` has `CLAUDE_CODE_USE_BEDROCK: "1"`).

### Migration steps

**Step 1: Clear all AWS Bedrock config**

Remove any Bedrock-related entries from **three places**:

1. `~/.claude/settings.json` (your global Claude settings) — remove from the `"env"` section:
```json
// Remove these lines:
"CLAUDE_CODE_USE_BEDROCK": "1",
"AWS_REGION": "...",
"AWS_DEFAULT_REGION": "...",
"ANTHROPIC_MODEL": "...",
"ANTHROPIC_DEFAULT_SONNET_MODEL": "...",
"ANTHROPIC_DEFAULT_OPUS_MODEL": "...",
"ANTHROPIC_DEFAULT_HAIKU_MODEL": "..."
```

2. `dx-claude/.claude/settings.local.json` — same `"env"` keys as above, if present.

3. `~/.bashrc` (or `~/.zshrc`) — remove any exported Bedrock env vars, e.g.:
```bash
# Remove lines like these if present:
export CLAUDE_CODE_USE_BEDROCK=1
export AWS_REGION=...
```

Restart your shell after editing `.bashrc`.

**Step 2: Authenticate with Anthropic Enterprise**

Choose one of these two methods:

**Method A — `/logout` followed by `/login` (recommended, easiest):**

> **Important:** The `/logout` and `/login` commands only appear once all AWS/Bedrock config is cleared (Step 1) and Claude is restarted. If you don't see them, double-check all three locations in Step 1, then restart Claude.

```bash
# Start Claude from dx-claude directory
claude

# Inside Claude, first log out of the AWS session, then log in with Anthropic Enterprise:
/logout
/login
# /login will give you a URL and ask you to paste back a code — works great on Linux/WSL2
```

**Method B — `setup-token` (persistent, survives restarts):**
```bash
# Generate a 1-year OAuth token
claude setup-token

# Add it to your ~/.bashrc (or ~/.zshrc)
export CLAUDE_CODE_OAUTH_TOKEN="<paste-token-here>"

# Reload your shell
source ~/.bashrc
```

> **Linux/WSL2 note:** `claude auth login` may appear to work but then freeze — the browser flow gets stuck waiting for a callback. Use `/login` or `setup-token` instead.

**Step 3: Update your local settings**

Apply the relevant changes from `.claude/settings.local.json.dist` to your existing `.claude/settings.local.json`:
- Set `"CLAUDE_CODE_USE_BEDROCK": "0"` in the `env` section (or remove it — `0` is the default)
- Add `"autoUpdatesChannel": "stable"` if you want automatic updates on the stable channel (or `"latest"` if you prefer cutting-edge)

> **Plugin incompatibility after update?** If Claude fails to start due to incompatible plugin files, switch to the latest channel and update: set `"autoUpdatesChannel": "latest"` in `.claude/settings.local.json`, then run `claude update`. This will resolve itself once the next stable release is out.

**Step 4: Verify it works**
```bash
claude
# Should start without any AWS credential prompts
```

### AWS Bedrock is still used in CI

CI (GitHub Actions) continues to use AWS Bedrock automatically. The `dx-claude-setup` action merges `.claude/settings.aws-bedrock-override.json.dist` on top of the local settings, which re-enables Bedrock for the CI environment. No action needed from you.

---

## Setup

> **Have Anthropic Enterprise access?** If you received the "Welcome to Anthropic Claude Enterprise Access" email, skip steps 2–8 (AWS/Bedrock setup) and authenticate as described in the [Migrating from AWS Bedrock to Anthropic Enterprise](#-migrating-from-aws-bedrock-to-anthropic-enterprise) section above instead.

> **Still using AWS Bedrock?** If you have not received Anthropic Enterprise access yet, apply the fields from `.claude/settings.aws-bedrock-override.json.dist` into your `.claude/settings.local.json` to configure Bedrock authentication.

1. Install Claude Code CLI tool using the native installer (recommended):
```sh
curl -fsSL https://claude.ai/install.sh | bash
```
> **Migrating from npm?** Native installation is now available and everyone should switch to it. If you previously installed via `npm install -g @anthropic-ai/claude-code`, remove it first with `npm uninstall -g @anthropic-ai/claude-code` before running the native installer above.
2. Follow setup steps at https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/local-environment.md#aws-cli-and-aws-sdk to have your aws config setup correctly
3. **IMPORTANT**: Do NOT have a `[default]` section in your `~/.aws/credentials` and `~/.aws/config` files. If you have one, remove it or rename it to a different profile name. Claude Code will use `[default]` credentials over the `awsCredentialExport` command in `.claude/settings.json`, which can lead to AWS Bedrock permission errors. See [AWS Configuration Troubleshooting](#aws-configuration-troubleshooting) below for more details.
4. Install [aws-vault](https://github.com/ByteNess/aws-vault)
5. Install [zenity](https://gitlab.gnome.org/GNOME/zenity) for graphical MFA prompts (Linux only)
   ```bash
   sudo apt update
   sudo apt install zenity
   ```
   *Note: zenity provides a GUI dialog for MFA input when using aws-vault, eliminating the need for terminal-based password entry.*
6. Install at least one of [Vaulting Backends](https://github.com/ByteNess/aws-vault?tab=readme-ov-file#vaulting-backends) for `aws-vault` like
   - [pass](https://www.passwordstore.org/)
   - [Gnome Keyring](https://wiki.gnome.org/Projects/GnomeKeyring)
   - [macOS Keychain](https://support.apple.com/en-au/guide/keychain-access/welcome/mac) (usually already available on macOS)
7. Add credentials for `nice-identity` profile using `aws-vault add nice-identity`
   **Note:** verify that this step did not add any lines to your `[profile nice-identity]` in your `~/.aws/config`. The profile should exist in the config file, but it should be empty.
8. Login to `be-eu1` profile using `aws-vault login be-eu1` (you will be asked for your MFA)
   - **Linux users:** Add `--prompt=zenity` flag or set `AWS_VAULT_PROMPT=zenity` environment variable for graphical MFA prompts (see [Improving AWS Authentication Experience](#improving-aws-authentication-experience) below)
9. Install [Node.js](https://nodejs.org/) (v24 or later). Recommended installation via [nvm](https://github.com/nvm-sh/nvm):
   ```bash
   curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | bash
   # Restart your shell, then:
   nvm install 24
   ```
   *Node.js is required by `cxone-kb` CLI tool and `@anthropic-ai/sandbox-runtime`.*
10. Install [jq](https://stedolan.github.io/jq/) for JSON processing (on macOS you can use `brew install jq`)
11. Install [tmux](https://github.com/tmux/tmux/wiki) for terminal multiplexing (on macOS you can use `brew install tmux`)
12. Install [astral-uv](https://docs.astral.sh/uv/) (on Ubuntu, you can use `sudo snap install astral-uv --classic`)
13. Install python [mcp-proxy](https://github.com/sparfenyuk/mcp-proxy) using `uv tool install mcp-proxy`
14. Add MCP server hosts to your /etc/hosts file (required for SSH tunnel access):

```bash
# NA1 Lower Environments
127.0.0.1        do-de-mcp-server.digeng.dev.internal
127.0.0.1        to-de-mcp-server.digeng.test.internal
127.0.0.1        pfor-de-mcp-server.digeng.perf.internal
127.0.0.1        so-de-mcp-server.digeng.staging.internal

# Production Environments
127.0.0.1        acae-de-mcp-server.digeng.prod.internal
127.0.0.1        aa-de-mcp-server.digeng.prod.internal
127.0.0.1        am-de-mcp-server.digeng.prod.internal
127.0.0.1        af-de-mcp-server.digeng.prod.internal
127.0.0.1        acos-de-mcp-server.digeng.prod.internal
127.0.0.1        aj-de-mcp-server.digeng.prod.internal
127.0.0.1        acsl-de-mcp-server.digeng.prod.internal
127.0.0.1        ao-de-mcp-server.digeng.prod.internal
127.0.0.1        acva-de-mcp-server.digeng.prod.internal
127.0.0.1        al-de-mcp-server.digeng.prod.internal
127.0.0.1        acct-de-mcp-server.digeng.prod.internal
```

15. Copy dist files
```sh
cp .mcp.json.dist .mcp.json
cp .claude/settings.local.json.dist .claude/settings.local.json
cp .tmux.conf.dist .tmux.conf
cp .env.dist .env
# Optional: If you plan to use Kibana MCP servers
cp .mcp.kibana.json.dist .mcp.kibana.json
```
The `statusLine.command` path in `.claude/settings.local.json` uses a `{{DX_CLAUDE_ROOT}}` placeholder. If you ran `./scripts/setup/install-prerequisites.sh`, the placeholder is replaced automatically with the correct absolute path. If you copied the dist file manually, replace `{{DX_CLAUDE_ROOT}}` with the absolute path to your dx-claude checkout (e.g., `/home/youruser/projects/nice/dx-claude`).

### Using Multiple MCP Configuration Files

Claude Code supports loading multiple MCP configuration files that get merged together. This allows you to:
- Keep core MCP servers in `.mcp.json` (GitHub, Atlassian, MySQL, etc.)
- Optionally add Kibana servers from `.mcp.kibana.json` when needed

**How it works:**
```bash
# Start Claude with multiple configs
claude --mcp-config .mcp.json .mcp.kibana.json

# The configs are merged, so you get all servers from both files
# .mcp.json: github, atlassian, mysql, docker, prometheus, ecs, chrome-devtools, jenkins
# .mcp.kibana.json: 15 Kibana servers (all environments)
```

**When to use:**
- **Don't need Kibana?** Just use `claude` (uses default `.mcp.json`)
- **Need Kibana?** Use `claude --mcp-config .mcp.json .mcp.kibana.json`

**For launch scripts:**
Edit your launch scripts (like `start-supervisor.sh`) to include both configs:
```bash
# Before:
exec claude -f SUPERVISOR.md

# After (with Kibana):
exec claude --mcp-config .mcp.json .mcp.kibana.json -f SUPERVISOR.md
```

16. **Configure Teams notifications** (optional but recommended):
   - Edit `.env` and set the Teams webhook URL(s). Three channels are supported:
     - `DX_CLAUDE_TEAMS_WEBHOOK_URL` — dx-claude channel (general notifications; used by long-term memory system and other features)
     - `DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL` — devops channel (infrastructure and deployment notifications)
     - `DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL` — development channel (wide public announcements)
     - `DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL` — scrum channel (daily standup summaries)
   - Find the webhook URLs in [developers-manifest/files/accounts.kdbx](https://github.com/BrandEmbassy/developers-manifest/blob/master/files/accounts.kdbx)
   - Look for entries named `dx-claude-teams-webhook-url`, `dx-claude-teams-devops-webhook-url`, `dx-claude-teams-development-webhook-url`, and `dx-claude-teams-scrum-webhook-url`
   - **Note**: The `dx-claude-teams-scrum-webhook-url` entry in `developers-manifest/files/accounts.kdbx` is currently configured for the **DX Platform Pune** team. If you want to use the `daily-scrum-update` skill for a different team, first add a new entry in `developers-manifest/files/accounts.kdbx` with your team's scrum channel webhook URL, then set `DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL` to that value.
   - At minimum, set `DX_CLAUDE_TEAMS_WEBHOOK_URL` to enable Teams notifications

17. **Clone repositories** that you plan to work with to `repos` directory:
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
Alternatively, if you don't have ssh setup, you can use `gh auth login` to set up authentication for `gh` CLI tool and then clone using `gh repo clone BrandEmbassy/repo-name`.

18. **Update repository skills**:
```sh
./scripts/update-repository-skills.sh
```
This aggregates repository-specific skills from all cloned repositories into the global `skills/` directory, making them available to Claude across all your work.

*Note: If you have SSH key passwords and encounter repeated password prompts when running this script, see the [SSH Key Password Management](#ssh-key-password-management) section below.*

19. **Install git hooks**:
```sh
./scripts/install-git-hooks.sh
```
This installs shared git hooks (like pre-push protection for master/main branches) that help prevent common git mistakes.

20. **Verify your setup**:
```sh
./scripts/verify-setup.sh
```
This checks all required tools, configuration files (including `.env`), repository clones, and MCP server connectivity to ensure everything is properly configured.

21. **Install `cxone-kb` CLI** (optional — for institutional knowledge base):
```sh
cd tools/cxone-kb
npm install
npm run build
npm link
cd ../..
```
This makes the `cxone-kb` command available globally for searching, creating, and managing knowledge base entries. Authentication works automatically via `gh auth token` if you're logged in with `gh`. See [tools/cxone-kb/README.md](tools/cxone-kb/README.md) for full documentation and usage examples.

### AWS Configuration Troubleshooting

**IMPORTANT**: If Claude Code is not using your `awsCredentialExport` command from `.claude/settings.json`, check your `~/.aws/credentials` file for a `[default]` section.

**The Problem:**
Claude Code prioritizes AWS credentials in this order:
1. Existing valid AWS credentials in environment (including `[default]` profile)
2. The `awsCredentialExport` command from `.claude/settings.json`

If you have a `[default]` section in `~/.aws/credentials`, Claude Code will use those credentials and skip running your `awsCredentialExport` command. This often leads to AWS Bedrock permission errors because the default credentials don't have the necessary permissions.

**How to Detect:**
Look for this log message in `~/.claude/debug/latest`:
```
Fetched AWS caller identity, skipping AWS credential export command
```

This indicates Claude Code found existing AWS credentials and is NOT using your `awsCredentialExport` command.

**Solution:**
Remove or rename the `[default]` section from `~/.aws/credentials`:

After making this change, restart Claude Code to ensure it uses the `awsCredentialExport` command from your settings.

### Recovering from Expired AWS Credentials when using pass as vaulting backend

**Background:**
Company policy enforces AWS credential rotation every 3 months. When your credentials expire and you're using `pass` as your aws-vault backend, you'll need to remove the old credentials and re-add them.

**Symptoms of Expired Credentials:**
- `aws-vault` commands fail with authentication errors
- AWS operations return "Invalid credentials" or "Expired token" errors

**Recovery Steps:**
1. Remove the old credentials from pass:
   ```bash
   pass rm nice-identity
   ```

2. Add fresh credentials:
   ```bash
   aws-vault add nice-identity
   ```
   You'll be prompted to enter your new AWS Access Key ID and Secret Access Key.

3. Verify the credentials work:
   ```bash
   aws-vault login be-eu1
   ```

### Improving AWS Authentication Experience

- **Graphical MFA prompts (Linux):** `aws-vault exec be-eu1 --prompt=zenity -- claude` or set `export AWS_VAULT_PROMPT=zenity` in shell profile
- **Extend token duration:** Add `duration_seconds = 43200` to `be-eu1` profile in `~/.aws/config` for 12-hour sessions

### WSL2 Intel GPU Driver Issue with aws-vault

**Problem:** On WSL2 systems with Intel integrated GPUs, GPU driver initialization messages can leak into aws-vault MFA token input, causing AWS STS validation errors.

**Symptoms:**
```
aws-vault: error: login: operation error STS: AssumeRole, https response error StatusCode: 400
api error ValidationError: Value 'dllPath = , dllName = libigdgmm2_w.so.2 ... 462803' at 'tokenCode'
failed to satisfy constraint: Member must satisfy regular expression pattern: [\d]*
```

**Root Cause:** Intel GPU driver libraries (`libigdgmm`) output diagnostic information to stdout during initialization, which gets captured by aws-vault as part of the MFA token value.

**Solution:** Disable hardware GPU acceleration by adding `LIBGL_ALWAYS_SOFTWARE=1` to your AWS credential export command:

1. Edit `.claude/settings.local.json`
2. Update the `awsCredentialExport` field:
   ```json
   "awsCredentialExport": "LIBGL_ALWAYS_SOFTWARE=1 aws-vault exec be-eu1 --json | jq '{Credentials:{AccessKeyId:.AccessKeyId, SecretAccessKey:.SecretAccessKey, SessionToken:.SessionToken}}'"
   ```

**Note:** This issue appears to be specific to Intel CPUs with integrated graphics. AMD CPU users have not reported this problem.

**Alternative fixes:**
- Update WSL2: `wsl --update` (from Windows PowerShell)
- Update Intel GPU drivers on Windows host

### Configuring MCP servers

**Important:** SSH tunnel is required to connect to Prometheus, ECS and Kibana MCP servers as they run in environment-specific internal networks.

**Example SSH Tunnels (adjust port based on environment):**
- **NA1 DEV:** `ssh <user-name>@34.212.153.83 -L 10002:do-de-mcp-server:80`
- **NA1 TEST:** `ssh <user-name>@34.214.167.40 -L 20002:to-de-mcp-server:80`
- **NA1 STAGING:** `ssh <user-name>@34.223.231.181 -L 30002:so-de-mcp-server:80`
- **NA1 PERF:** `ssh <user-name>@34.218.34.179 -L 50002:pfor-de-mcp-server:80`

For production environments, refer to [environments.yml](https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/environments.yml) for specific bastion IPs and tunnel commands.

#### Github MCP
For `github` MCP, you need to fill in `GITHUB_PERSONAL_ACCESS_TOKEN` to your `.mcp.json` file. You can use fine-grained token configured like this, just include all the repositories that want Claude to work with.
![dx-claude-fine-grained-token.png](docs/dx-claude-fine-grained-token.png)

##### Context Optimization: Restricted Tool Set

**Why we restrict GitHub MCP tools:**
The GitHub MCP server can expose 49 different tools, consuming ~35k tokens of context. To optimize Claude's working memory, we've configured it to expose only **20 essential tools** (~12k tokens), achieving a **60% reduction** in context footprint.

**Tools included (20):**
- **Issues (6):** Read, write, comment, search, list issues and issue types
- **Pull Requests (10):** Read, create, update, merge, review, comment, search, list PRs, request Copilot reviews
- **Code/Search (3):** Get file contents, search code, search repositories
- **File Operations (1):** Create or update files

**Tools excluded (29):**
- **Workflows/Actions:** Use GitHub UI or `gh` CLI for workflow management
- **Git Operations:** Use `git` CLI for branches, commits, logs (`git branch`, `git checkout -b`, `git log`, etc.)
- **Releases/Tags:** Rarely needed in daily workflow
- **Repository Management:** Creating repos, forking, etc.

**How it works:**
The `.mcp.json` configuration uses the `--tools` flag to specify an explicit allowlist:
```json
"args": [
  "--tools",
  "issue_read,issue_write,add_issue_comment,search_issues,..."
]
```

**Adding more tools if needed:**
If you encounter a scenario where a restricted tool is needed:
1. Identify the tool name from the [GitHub MCP documentation](https://github.com/github/github-mcp-server)
2. Add it to the `--tools` comma-separated list in `.mcp.json`
3. Restart Claude Code to load the updated configuration
4. Consider whether the tool should be permanently added to `.mcp.json.dist`

#### Atlassian MCP
For `atlassian` MCP, you need to create API tokens for both JIRA and Confluence. The new MCP server uses direct API token authentication instead of browser flows.

**Setup Steps:**
1. **Create Atlassian API Token:**
   - Go to [Atlassian Account Settings](https://id.atlassian.com/manage-profile/security/api-tokens)
   - Click "Create API token"
   - Enter a label (e.g., "dx-claude MCP")
   - Copy the generated token

   ![Atlassian API Token Setup](docs/atlassian-api-token.png)

2. **Update .mcp.json configuration:**
   ```bash
   # Edit your .mcp.json file and replace the placeholder values:
   "CONFLUENCE_USERNAME": "your.email@niceincontact.com",
   "CONFLUENCE_API_TOKEN": "<your-api-token-here>",
   "JIRA_USERNAME": "your.email@niceincontact.com",
   "JIRA_API_TOKEN": "<your-api-token-here>"
   ```

**Important Notes:**
- Use the same API token for both JIRA and Confluence (they share authentication)
- Replace `<username>` in the config with your actual email address
- Never commit your actual API tokens to git (they're already in .gitignore)

**Skills for Atlassian MCP:**
- [jira-story-creation](skills/jira-story-creation/SKILL.md)

#### MySQL MCP
For `mcp-server-mysql`, you need to have your RDS running and accessible on `localhost:3306` or alternatively update the env variables in `.mcp.json` file.

Note: Currently, versions above `2.0.3` are not working with Claude Code, so the package version is locked to `2.0.3` for now.

#### Prometheus MCP

Can be used to query metrics from Prometheus instances. It's recommended to provide specific metric names when querying, as exploring a full list of existing metrics returns a very large result set.

**MCP Server:** `prometheus-na1-dev` (currently only NA1 DEV environment is configured)

#### ECS MCP

Can be used to query information from the AWS ECS.

**MCP Server:** `ecs-na1-dev` (currently only NA1 DEV environment is configured)

#### Jenkins MCP

Can be used to interact with Jenkins CI/CD server for build information, job status, and console output analysis.

**Configuration:**

1. **Get your Jenkins username:**
   - Navigate to Jenkins: https://jenkins-eu1.brandembassy.com/
   - In the central section, look for "Jenkins User ID" (see image below)

   ![Jenkins Username Location](docs/jenkins-username.png)

2. **Create Jenkins API Token:**
   - Click your username (top right)
   - Click "Security" on the right side
   - Click "Add new token" button
   - Give it a name (e.g., "dx-claude MCP")
   - Click "Generate" and copy the token

   ![Jenkins API Token Creation](docs/jenkins-token.png)

⚠️ **MANDATORY: Jenkins MCP Must Stay Read-Only**

The Jenkins MCP server configuration **MUST** include the `--read-only` flag. This is **MANDATORY** and checked by the environment verification script. Removing this flag is **strictly prohibited**.

If you remove the `--read-only` flag, any resulting damage will be your responsibility.

3. **Update .mcp.json configuration:**
   ```bash
   # Edit your .mcp.json file and replace the placeholder values in the jenkins section:
   "jenkins": {
     "command": "uvx",
     "args": [
       "mcp-jenkins",
       "--jenkins-url",
       "https://jenkins-eu1.brandembassy.com/",
       "--jenkins-username",
       "your.username",
       "--jenkins-password",
       "your-jenkins-api-token-here",
       "--read-only"
     ]
   }
   ```

**MCP Server:** `jenkins` (read-only mode enabled)

**Important Notes:**
- Runs in read-only mode to prevent accidental modifications
- API token is safer than password and recommended by Jenkins
- Configuration is optional - dx-claude works without Jenkins MCP

**Available Operations:**
- View job information and configurations
- Check build status and history
- Read console output and test reports
- Query queue and node information

#### Kibana MCP

Query Kibana logs across 15 environments (4 lower + 11 production). Configured in `.mcp.kibana.json` for optional loading.

**Configuration:**

**Option 1: Automated Setup (Recommended)**
   ```bash
   # Run the setup script with your Kibana password
   ./scripts/setup-kibana-credentials.sh -p 'YOUR_KIBANA_PASSWORD'

   # Or run without arguments to be prompted for password
   ./scripts/setup-kibana-credentials.sh
   ```

   This script will:
   - Create `.mcp.kibana.json` from the dist file if it doesn't exist
   - Update the password for all 15 Kibana environments
   - Create a backup of existing configuration
   - Validate the changes

**Option 2: Manual Setup**

1. **Copy the template file:**
   ```bash
   cp .mcp.kibana.json.dist .mcp.kibana.json
   ```

2. **Update credentials:**
   - Edit `.mcp.kibana.json` and replace `YOUR_KIBANA_PASSWORD_HERE` with the actual Kibana password
   - Find the password in [developers-manifest/files/accounts.kdbx](https://github.com/BrandEmbassy/developers-manifest/blob/master/files/accounts.kdbx)
   - Look for the "Kibana - developers" entry
   - The username (`developers`) is already configured

**Enable Kibana:**
```bash
# Without Kibana (faster)
claude

# With Kibana
claude --mcp-config .mcp.json .mcp.kibana.json

# With supervisor + Kibana
claude --mcp-config .mcp.json .mcp.kibana.json -f SUPERVISOR.md
```

**Requirements:**
- SSH tunnel to environment networks before querying
- `.mcp.kibana.json` must exist with real credentials (copy from `.mcp.kibana.json.dist` and update password)

**Skills:** [kibana-general-usage](skills/kibana-general-usage/SKILL.md), [kibana-efficiently-discover-unique-errors](skills/kibana-efficiently-discover-unique-errors/SKILL.md), [kibana-chat-flow-investigation](skills/kibana-chat-flow-investigation/SKILL.md), [kibana-traffic-aggregation-by-integration](skills/kibana-traffic-aggregation-by-integration/SKILL.md)

## Getting started

### 🚀 First time using dx-claude?

Get a guided introduction that shows you the key capabilities and workflows:

```
Ask Claude: "How do I get started with this dx-claude environment?"
```

This interactive onboarding covers cross-repository development, parallel task management, institutional memory, and tool integrations.

### Slide Presentation

A visual overview of dx-claude is available as a [Slidev](https://sli.dev/) presentation in `docs/getting-started/`. To run it locally:

```bash
cd docs/getting-started
npm install
npm run dev
```

This opens an interactive slide deck covering setup, architecture, core systems (MCP, Skills, BMAD), and AI insights.

### Running Claude

**The natural evolution of Claude usage:**

#### 1. Single `claude` Instance (Start Here)

For most development work, just run:
```sh
claude
```

This is the recommended starting point for normal development work.

#### 2. Multiple `claude` Instances (No Teams)

As you get more comfortable, you can open multiple terminals, each running `claude`, working on different tasks:
- ✅ **Safe**: Different repositories
- ✅ **Safe**: Same repository, different areas (no file conflicts)
- ⚠️ **Risky**: Same repository, same files (risk overwriting each other's changes)

Simply open new terminal windows/tabs and run `claude` in each.

#### 3. Claude Teams (Coordinated Parallel Work)

When you need multiple agents working together with coordination, Claude Teams lets you spawn and orchestrate a group of agents from a single "team lead" conversation.

**Official documentation**: https://docs.anthropic.com/en/docs/claude-code/teams

**Prerequisite**: Claude Teams requires tmux because each teammate agent runs in its own tmux pane. Start Claude inside tmux by running:
```sh
./start-claude.sh
```

##### How Claude Teams Work

When you ask Claude to use a team, the following happens:

1. **Team creation**: A team is created with a shared task list. Your Claude session becomes the "team lead."
2. **Agent spawning**: The team lead spawns teammate agents using the `Task` tool. Each teammate runs as a separate Claude process (in a tmux pane) with its own conversation context.
3. **Task assignment**: Work is organized through a shared task list. Tasks can have dependencies (`blockedBy`/`blocks`) and owners.
4. **Inter-agent messaging**: Agents communicate via `SendMessage`. Messages are delivered to the recipient's mailbox and processed when the recipient starts its next turn.
5. **Turn-based execution**: Each agent operates in "turns" — one turn is a complete agentic loop (receive input → think → call tools → respond → go idle). Agents go idle between turns and wake up when new messages arrive.
6. **Shutdown**: When work is done, the team lead sends shutdown requests and cleans up the team.

##### Message Delivery Mechanics

Understanding how messages are delivered is important for designing effective multi-agent workflows:

- **Batched delivery**: When multiple messages are queued for an agent, they are all delivered together in a single turn. The agent does not wake up separately for each message.
- **Idle agents**: An idle agent wakes up when a message arrives. If several messages arrive in quick succession (within a few seconds), the system batches them into one turn.
- **Busy agents**: If an agent is mid-turn when messages arrive, those messages are queued and delivered at the start of the agent's next turn.
- **Automatic idle notifications**: After every turn, an agent automatically sends an idle notification to the team lead. This is normal and expected — idle just means "waiting for input."

##### Prompt Engineering for Teams — The Most Important Step

**The quality of your team's output is directly proportional to the quality of your team lead prompt.** This is where most of the thinking should happen.

A well-designed prompt should include:
- **Clear role definitions** for each agent the team lead will spawn
- **Explicit communication topology** — which agents talk to which (not every agent needs to know about every other agent)
- **Specific model selection** — you can tell the team lead which models to use for each agent (e.g., `sonnet` for straightforward tasks, `opus` for complex reasoning, `haiku` for quick/cheap tasks)
- **Task decomposition strategy** — how work should be broken down and distributed
- **Coordination protocol** — when agents should report back, what constitutes "done"
- **Error handling guidance** — what to do when an agent gets stuck

**Invest time in your prompt.** It is significantly better to spend extra time refining your team lead prompt — ensuring agents have detailed understanding of their roles, clear boundaries, and well-defined communication patterns — than to rush into execution and spend twice that time trying to untangle a sub-optimal result. An agent that doesn't understand its role will produce work that needs to be redone.

That said, don't let perfectionism prevent experimentation. Start with a simple team (2-3 agents), observe how they interact, and iterate on your prompts based on what you learn. Each run teaches you something about effective agent coordination.

##### Practical Tips

- **Start small**: Try a 2-agent team before attempting complex multi-agent workflows
- **Be explicit about names**: Agents communicate by name (e.g., `recipient: "researcher"`). Hardcode these in your prompt rather than relying on discovery for simple topologies
- **Model selection matters**: Tell the team lead which models to use — `sonnet` is fast and capable for most tasks, `opus` for tasks requiring deep reasoning, `haiku` for lightweight/cheap operations
- **Monitor via idle notifications**: The team lead receives idle notifications after every teammate turn. These include a summary of what the agent did (e.g., `[to beta] Round 1: First riddle sent`)
- **Use the task list**: Create tasks with clear descriptions, assign owners, and set dependencies. This gives structure to parallel work
- **Agents can't hear your thoughts**: The team lead must use `SendMessage` to communicate with teammates — plain text output is only visible to the user, not to other agents

##### Examples

**Simple example — no dependencies, agents talk to each other:**

```
You are a team lead agent. Lead a team of 2 agents which will ask short
riddles to each other. They will go at it for 3 rounds. Report back the
result. Use sonnet models for both agents.
```

This creates two agents that message each other directly in a ping-pong pattern. The team lead orchestrates startup, monitors progress via idle notifications, and collects the final summary. No task dependencies needed — the agents coordinate purely through messaging.

**Complex example — dependencies between agents:**

```
Create a team of 3 agents: one to research the current authentication flow,
one to draft the new OAuth implementation, and one to write tests.
Use sonnet for the researcher and test writer, opus for the implementer.
The implementer should wait for the researcher's findings before starting.
```

Here the team lead creates task dependencies so the implementer is blocked until the researcher completes. The test writer can start in parallel with the implementer or wait for the implementation — the team lead decides based on context.

In both cases, Claude handles team creation, task setup, agent spawning, and coordination. Your job is to describe the goal, the roles, and any constraints clearly enough that the agents can work autonomously.

#### 4. SUPERVISOR Mode with Git Worktrees (Advanced)

**⚠️ Only for advanced users** who specifically need multiple agents working on the **same repository simultaneously** with isolated branches via git worktrees.

**When you need this:**
- Multiple agents must modify the same repository at the same time
- Each agent needs isolated branches without conflicts
- You understand git worktrees and their trade-offs

Start `claude` with the `SUPERVISOR.md` context:
```sh
./start-supervisor.sh
```

Start with session recovery:
```sh
./start-supervisor-and-recover-session.sh
```

**Note**: For most parallel work scenarios, steps 2-3 above are sufficient. Git worktrees add complexity and should only be used when specifically needed.

## 🤖 GitHub Integration - Invoke Claude with @mentions

You can also invoke Claude directly from GitHub issues and pull requests! Simply mention `@claude` in a comment to get assistance without setting up a local environment.

### ✨ How it works
- **In Issues**: Comment with `@claude` to get help with bug analysis, feature suggestions, or code investigations
- **In Pull Requests**: Mention `@claude` to request code reviews, architectural feedback, or implementation suggestions
- **Quick turnaround**: Claude responds directly in the GitHub thread within minutes

### ⚠️ Limitations compared to local usage
- **Limited MCP access**: GitHub MCP is always available; Atlassian MCP (JIRA/Confluence) is available only if you're configured in the system (see below)
- **Repository scope**: Claude can only work with the specific repository where it's mentioned
- **No persistent sessions**: Each mention starts a fresh conversation
- **Reduced capabilities**: Complex multi-repo workflows and advanced debugging are better suited for local usage

### 💡 Best use cases for GitHub mentions
- Quick code reviews and suggestions
- Bug identification from error logs or stack traces
- Documentation updates and clarifications
- Simple configuration changes
- PR feedback and architectural discussions
- JIRA ticket analysis (if Atlassian MCP access is configured)
- Confluence documentation lookup (if Atlassian MCP access is configured)

### 🔐 Getting Atlassian MCP Access for CI Claude

To enable CI Claude to access JIRA and Confluence when you mention `@claude` in GitHub issues or PR comments, you need to be added to the system configuration.

**📧 Contact Jiri Bok on Teams with the following information:**
1. **Your GitHub username** (e.g., `johndoe`)
2. **Your Atlassian username/email** (e.g., `john.doe@niceincontact.com`)
3. **Your Atlassian API token** (create one at [Atlassian Account Settings](https://id.atlassian.com/manage-profile/security/api-tokens))

**⚡ Once configured, CI Claude will have read-only access to:**
- **JIRA**: Read tickets, search issues, browse sprints/boards, add comments to tickets
- **Confluence**: Read pages, search documentation, browse team wikis

**🔍 How to verify access:**
When CI Claude runs, check the setup logs in the GitHub Actions workflow. You'll see either:
- ✅ `User yourname has Atlassian credentials - including Atlassian MCP`
- ⚠️ `User yourname has no Atlassian credentials - removing Atlassian MCP`

*For complex tasks involving multiple repositories, database operations, or extensive debugging, consider using the full local dx-claude environment instead.*

## Common pitfalls
If your are on Mac OS and you get `Error: Raw mode is not supported on the current process.stdin` you probably have some wrappers interfering with the command itself, or you are trying to pipe in some input into `claude`, ie `echo "Say hello!" | claude`.

Add this to your `~/.tmux.conf`  to make `tmux` start new shells without any wrappers using `zsh -f`
```
# use your actual zsh path (check with: command -v zsh)
set -g default-shell /bin/zsh
set -g default-command '/bin/zsh -f'
```

## SSH Key Password Management

If you have SSH keys protected with passwords and encounter repeated password prompts when running scripts like `scripts/update-repository-skills.sh`, you should consider using **keychain** to manage your SSH agent sessions.

### Problem
Scripts that perform multiple git operations (like `update-repository-skills.sh`) may prompt for your SSH key password multiple times, which can be frustrating and time-consuming.

### Solution: Install and Configure Keychain

**Important Note:** Keychain is sensitive to SSH key filenames. It expects standard naming conventions like:
- `id_ed25519` (for Ed25519 keys)
- `id_rsa` (for RSA keys)
- `id_ecdsa` (for ECDSA keys)
- `id_dsa` (for DSA keys, though deprecated)

#### Setup Steps

1. **Install keychain:**
   ```bash
   sudo apt update
   sudo apt install keychain
   ```

2. **Add keychain initialization to your shell configuration** (add to `~/.bashrc` or `~/.zshrc`):
   ```bash
   # Initialize keychain lazily – will only prompt when SSH key is first needed
   if [ -x "$(command -v keychain)" ]; then
     eval "$(keychain --quiet --eval --agents ssh id_ed25519)"
   fi
   ```

   **Replace `id_ed25519` with your actual SSH key filename**. Check your `~/.ssh/` directory to confirm the correct filename.

3. **Reload your shell:**
   ```bash
   source ~/.bashrc
   # or
   source ~/.zshrc
   ```

#### How It Works

- **First terminal session:** No prompt when opening a new terminal
- **First git/SSH operation:** You'll be prompted once for your SSH key password
- **Subsequent operations:** No additional prompts for the same WSL/terminal session
- **Persistence:** The SSH agent runs in the background and persists until you shut down WSL (`wsl --shutdown`) or reboot

#### Optional: Quieter Output

If you don't want keychain to display status messages when opening terminals, use:
```bash
eval "$(keychain --quiet --eval --agents ssh id_ed25519)" >/dev/null 2>&1
```

#### Benefits

✅ **Single password prompt per session**
✅ **No prompts when opening new terminals**
✅ **Works until WSL shutdown or system reboot**
✅ **Eliminates repeated prompts during script execution**

## Sandboxing

Claude Code can be secured at two independent levels. Both can be used together for maximum safety, especially when running agent teams with minimal permission disruptions.

| Layer | What it protects | How it works | Skill |
|-------|-----------------|--------------|-------|
| **Native Sandbox** | Command scope, network, filesystem writes | OS-level namespace isolation (Seatbelt on macOS, bubblewrap on Linux) | `setup-sandbox` |
| **ACL Sandbox** | OS-level file read/write access | Linux ACLs with dedicated `claude-code` user (**Linux only**) | `setup-acl-sandbox` |

### Claude Native Sandbox

Claude Code's built-in sandbox uses OS-level primitives to enforce filesystem and network isolation:
- **Filesystem writes** restricted to explicitly allowed directories only
- **Network access** restricted to whitelisted hosts only
- **Command execution** scope enforced for all child processes

**macOS:** Uses Seatbelt (built-in) — works out of the box with no prerequisites.

**Linux/WSL2:** Uses bubblewrap + socat — install with `sudo apt-get install bubblewrap socat`.

Toggle sandbox on/off with the `/sandbox` command inside Claude. When enabled with `autoAllowBashIfSandboxed: true` (default in `settings.local.json`), bash commands are auto-approved without prompting, while still being restricted by the sandbox boundaries.

**Check prerequisites:**
```bash
bash skills/setup-sandbox/check-sandbox-prerequisites.sh
```

**Troubleshooting (Linux) — `bwrap: loopback: Failed RTM_NEWADDR: Operation not permitted`:** This error means bubblewrap can't create a network namespace. On Ubuntu 23.10+ and 24.04, AppArmor restricts unprivileged user namespace creation by default, which blocks bwrap. Fix it with:

```bash
sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
# Persist across reboots:
echo 'kernel.apparmor_restrict_unprivileged_userns=0' | sudo tee /etc/sysctl.d/99-bwrap.conf
```

If you prefer a targeted fix rather than a system-wide change, unconfine only bwrap via AppArmor:
```bash
sudo ln -s /etc/apparmor.d/usr.bin.bwrap /etc/apparmor.d/disable/
sudo apparmor_parser -R /etc/apparmor.d/usr.bin.bwrap
```

If neither option is viable (e.g. inside a restricted container), disable the sandbox via `/sandbox`.

For full documentation see https://code.claude.com/docs/en/sandboxing.

### ACL Sandbox (OS-level filesystem isolation)

> **Linux only.** This sandbox relies on Linux-specific tools (`setfacl`/`getfacl`, `useradd`/`groupadd`/`usermod`, `getent`, Linux-style `stat -c`). It will not work on macOS, which uses a completely different ACL system (`chmod +a`) and user management (`dscl`, `sysadminctl`). A separate macOS-compatible skill will be introduced in the future. All scripts will fail fast with a clear error message if run on a non-Linux system.

The ACL sandbox creates an OS-level security perimeter using Linux ACLs and a dedicated `claude-code` system user. This restricts what files Claude can read and write at the operating system level, even if Claude's own internal permission checks are bypassed (e.g. with `--dangerously-skip-permissions`).

**What it restricts:**
- File reads/writes outside ACL-granted directories
- Access to system files, other users' home directories
- Any filesystem operation not explicitly allowed by ACLs

**Setup:**
```bash
cd skills/setup-acl-sandbox
cp claude-permissions.conf.dist claude-permissions.conf
# Edit claude-permissions.conf with your paths
sudo ./setup-sandbox.sh
```

See the [setup-acl-sandbox skill](skills/setup-acl-sandbox/SKILL.md) for full documentation including passwordless sudo, AWS credential proxy, and removal procedures.

### Using Both Layers Together (Recommended for Agent Teams)

For the highest security posture, especially when running Claude agent teams with `--dangerously-skip-permissions`:

1. **Native sandbox** restricts what commands Claude can run and what network hosts it can reach
2. **ACL sandbox** restricts what files Claude can access at the OS level, even if it bypasses its own permission prompts

This defense-in-depth approach means that even if one layer is circumvented, the other still provides protection. See [CLAUDE_AGENT_TEAMS.md](CLAUDE_AGENT_TEAMS.md) for the agent teams workflow.

## Peon Ping - Audio Notifications

[Peon Ping](https://github.com/PeonPing/peon-ping) plays audio sound effects when Claude completes tasks, asks for input, or encounters errors. It hooks into Claude Code's event system and plays voice lines from game characters.

### Installation

```bash
curl -fsSL https://raw.githubusercontent.com/PeonPing/peon-ping/main/install.sh | bash -s -- \
  --packs=dota2_axe,duke_nukem,glados,hd2_helldiver,milujipraci,peasant,peon,ra2_kirov,sc_battlecruiser,sc_kerrigan,tf2_engineer
```

This installs peon-ping with all packs used by the team. Available packs:

| Pack | Character |
|------|-----------|
| `dota2_axe` | Axe (Dota 2) |
| `duke_nukem` | Duke Nukem |
| `glados` | GLaDOS (Portal) |
| `hd2_helldiver` | Helldiver (Helldivers 2) |
| `milujipraci` | Miluji Práci |
| `peasant` | Human Peasant |
| `peon` | Orc Peon |
| `ra2_kirov` | RA2 Kirov Airship |
| `sc_battlecruiser` | StarCraft Battlecruiser |
| `sc_kerrigan` | Sarah Kerrigan (StarCraft) |
| `tf2_engineer` | TF2 Engineer |

### Usage

**Toggle sounds on/off** (inside Claude Code):
```
/peon-ping-toggle
```

**Switch active voice pack** for the current session:
```
/peon-ping-use
```

**Update peon-ping** and refresh all sound packs:
```bash
peon update
```

**Preview sounds** from a category:
```bash
peon preview session.start
peon preview task.complete
peon preview --list   # see all categories
```

**Check status:**
```bash
peon status
```

### Configuration

Configure volume, pack rotation, categories and other settings using the `/peon-ping-config` skill inside Claude Code, or edit `~/.claude/hooks/peon-ping/config.json` directly.

#### Configuring the active pack

The pack configuration lives in `~/.claude/hooks/peon-ping/config.json`. Key fields:

```json
{
  "active_pack": "peon",
  "pack_rotation_mode": "agentskill",
  "pack_rotation": ["milujipraci", "peon"]
}
```

- **`active_pack`** — default pack used when no session-specific override is set
- **`pack_rotation_mode`** — how packs are selected per session:
  - `"random"` — random pack each session
  - `"round-robin"` — rotate through `pack_rotation` list in order
  - `"agentskill"` — use session-specific assignment (set via `/peon-ping-use <pack>`)
- **`pack_rotation`** — list of packs to rotate through (used by `random` and `round-robin` modes)

**Quickest way to switch packs** — from any Claude Code session:
```
/peon-ping-use <pack_name>
```
This sets the pack for the current session and automatically enables `agentskill` rotation mode.

### Troubleshooting

**No sound playing:** Peon Ping requires an audio player (`pw-play`, `paplay`, or `aplay` on Linux). If you're in a remote/SSH environment, start the relay on your local machine first:
```bash
peon relay --daemon
```

**Audio player not found (WSL):** WSL doesn't come with audio players pre-installed. Peon-ping detects players in this priority order: `pw-play` > `paplay` > `ffplay` > `mpv` > `play` (SoX) > `aplay`. On a fresh WSL install, none of these may be available.

Easiest fix — install ffmpeg:
```bash
sudo apt update && sudo apt install -y ffmpeg
```
This provides `ffplay` for playback and `ffmpeg` for volume normalization. No extra config needed — peon-ping auto-detects `ffplay`.

Alternatively, if you already have PipeWire/PulseAudio set up in WSL:
```bash
# PipeWire (preferred, gives pw-play)
sudo apt install -y pipewire pipewire-audio-client-libraries

# OR PulseAudio (gives paplay)
sudo apt install -y pulseaudio-utils
```

WSL2 with Windows 11 includes built-in audio support via PulseAudio/PipeWire relay — sounds play through Windows automatically. On older Windows 10 setups, you may need to run a PulseAudio server on the Windows side.

Verify audio works after installing a player:
```bash
peon status
ffplay -nodisp -autoexit ~/.claude/hooks/peon-ping/packs/peon/sounds/PeonWhat1.wav
```

**`bwrap` sandbox error:** Claude Code's sandbox can block peon-ping from running. If you see `bwrap: Can't create file ...` errors, use `/sandbox` to toggle sandbox mode off, or peon-ping commands will fall back to running without sandbox automatically.

## Useful tips
- IMPORTANT - when you are done with the task, use `scripts/remove-task.sh <DE-12345>` to remove the task from tasks directory and clean up git worktrees
- You can ask Claude to update generate a new skill based on your current session, so that he can perform similar tasks in the future with less guidance needed
- Claude can help you write JIRA stories or break down JIRA epics into separate stories (and create them for you)
- Claude can access confluence, you might expand the [DX Claude knowledge](https://nice-ce-cxone-prod.atlassian.net/wiki/spaces/IN/pages/2635563049/DX+Claude+Knowledge+Base) when appropriate, just try to keep individual pages relatively small (for token efficiency)
- Likewise, you can ask Claude to help you update CLAUDE.md or SUPERVISOR.md if you see something that can be improved
- You can ask Claude to review comments in the PR it has prepared and work in the suggested changes, if they are sound
- Use `/cost` to get current cost of the session (without any discounts applied) to get a rough idea of how much the session costs

### TMux tips

#### Configuration
tmux loads configuration from exactly one file, searching these locations in priority order when started via the `start-*.sh` scripts:

1. **Project-specific config** (`.tmux.conf` in this dx-claude directory) - Used by the start-supervisor scripts when present
2. **User config** (`~/.tmux.conf` in your home directory) - Used when no project-specific config exists
3. **System defaults** - Used when no config files are found

The DX Claude environment provides a template that you can customize for this project:

```bash
cp .tmux.conf.dist .tmux.conf
```

**Important:** tmux uses exactly ONE configuration file - it does not combine or merge multiple files. When the supervisor scripts find `.tmux.conf` in the dx-claude directory, they use `tmux -f .tmux.conf` which loads ONLY that file and ignores your `~/.tmux.conf`. If no local `.tmux.conf` exists, tmux will search for and use your `~/.tmux.conf` instead.

#### Mouse Mode and Text Selection
By default, mouse mode is enabled in the DX Claude tmux configuration to make scrolling through history work smoothly.

**Selecting and Copying Text:**
When mouse mode is enabled, **hold down Shift** while selecting text to suppress tmux from capturing the mouse input. This allows you to:
- Select text normally with your mouse
- Copy text using your terminal's standard copy functionality (Ctrl+Shift+C or right-click → Copy)

**Clipboard Integration (Optional, Recommended):**
The `.tmux.conf.dist` template includes enhanced clipboard integration that provides seamless copy/paste between tmux and your system clipboard when mouse mode is enabled. To enable this:

1. **Choose your platform section** in `.tmux.conf` and uncomment the appropriate lines:
   - **Linux:** Requires `wl-clipboard` (`sudo apt install wl-clipboard`)
   - **macOS:** Uses built-in `pbcopy`/`pbpaste`

2. **Enhanced clipboard features when enabled:**
   - **Triple-click any line** → automatically copies to system clipboard
   - **Drag-select text** → automatically copies to system clipboard
   - **Press `y` in copy mode** → copies selection to system clipboard
   - **Right-click** → pastes from system clipboard

**Toggling Mouse Mode:**
- **Ctrl+b then m** - Toggles mouse mode on/off
- When toggled, tmux will display "Mouse ON" or "Mouse OFF" to confirm the current state

**Note:** The clipboard integration requires the vi-style keys setting (`setw -g mode-keys vi`) which is included in the template. Without this setting, the clipboard bindings won't work properly.

#### Basic Commands
- `ctrl-b :` - start command mode
  - `kill-window` - kill current window
- `ctrl-b n` - go to next window
- `ctrl-b p` - go to previous window

### Skills

Skills are physically stored in `.claude/skills/`. The top-level `skills/` path is a convenience symlink pointing to `.claude/skills/` — this layout is required for compatibility with Claude Code's bubblewrap (`bwrap`) sandbox on Linux (see [CHANGELOG.md](CHANGELOG.md) for details).

Read more about `skills` in [skills/SKILLS.md](skills/SKILLS.md). Each repository may have its own `skills` directory with specific skills for that repository, which are automatically aggregated using `scripts/update-repository-skills.sh`.

### Changelog

Notable changes and architectural decisions are documented in [CHANGELOG.md](CHANGELOG.md).
