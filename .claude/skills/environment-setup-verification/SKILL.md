---
name: Environment setup verification
description: Comprehensive verification of dx-claude environment setup including tools, configuration files, repositories, and MCP integrations
when_to_use: When verifying that the dx-claude development environment is properly configured and ready for use
allowed-tools: Bash, Read, mcp__github__get_file_contents, mcp__atlassian__jira_search, mcp__dx-mcp-server__current-time
---

# Environment Setup Verification

This skill provides comprehensive verification of your dx-claude environment setup, combining automated mechanical checks with MCP integration testing.

## Process Overview

The verification consists of two parts:
1. **Automated Script** (Step 1): Handles tools, config files, repositories, git setup, etc.
2. **MCP Integration Testing** (Steps 2-4): Claude tests actual connectivity to GitHub, Atlassian, and other MCP servers

## Step 1: Run Mechanical Verification

First, I'll run the automated verification script:

```bash
bash skills/environment-setup-verification/verify-setup.sh
```

This script checks all the mechanical aspects (tools, configuration files, repositories, AWS configuration, etc.) and provides specific guidance for any issues found.

**IMPORTANT - AWS Credentials Check:**
The script will check for a common issue where Claude Code uses `[default]` AWS credentials instead of the `awsCredentialExport` command from `.claude/settings.json`. If a `[default]` section exists in `~/.aws/credentials`, the script will warn you to remove or rename it, as this can cause AWS Bedrock permission errors.

## Step 2: GitHub MCP Integration Test

I'll test GitHub MCP connectivity by attempting to fetch repository information:

```
mcp__github__get_file_contents with a BrandEmbassy repository
```

**If this fails:**
- Token missing/invalid in .mcp.json → Script would have caught this with GitHub API test
- Fine-grained token missing repository access → Add repos to token permissions
- Network connectivity issues → Check internet connection

## Step 3: Atlassian MCP Integration Test

I'll test Atlassian MCP by performing a simple JIRA search:

```
mcp__atlassian__jira_search
  jql: "assignee = currentUser() ORDER BY updated DESC"
  limit: 1
```

**If this fails:**
- Authentication not completed → Run `claude`, type `/mcp`, select `atlassian`, complete browser auth
- Authentication expired → Repeat browser authentication process
- Network/permissions issues → Check VPN and Atlassian access

## Step 3.5: ChromaDB MCP Integration Test (Optional)

I'll test ChromaDB MCP connectivity by listing collections:

```
mcp__chroma__chroma_list_collections
```

**If this fails:**
- Credentials missing/invalid → Script would have caught this
- ChromaDB server unreachable → Check network connectivity
- Optional feature → Can continue without long-term memory

**Note:** ChromaDB is optional. If unavailable, Claude will work normally without persistent memory.

## Step 4: dx-claude MCP Server Test (Optional, skip for now)

*Note: Currently disabled per system reminder, will be enabled in future*

I'll test the dx-claude MCP server connectivity:

```
mcp__dx-mcp-server__current-time
```

**If this fails:**
- SSH tunnel not active → `ssh <user-name>@34.212.153.83 -L 10002:do-de-mcp-server:80`
- /etc/hosts missing → Script would have caught this
- Server unreachable → Check VPN connectivity

## AWS Configuration Issues

**Common Problem: `[default]` Profile in ~/.aws/credentials**

If Claude Code is not using the correct AWS credentials (indicated by permission errors with AWS Bedrock), check for this log message in `.claude/debug/latest`:
```
Fetched AWS caller identity, skipping AWS credential export command
```

This means Claude Code found existing AWS credentials (typically from a `[default]` profile) and is NOT running your `awsCredentialExport` command.

**Solution:**
Remove or rename the `[default]` section from `~/.aws/credentials`. The verification script will detect this issue and provide guidance.

## MCP Troubleshooting

**GitHub MCP Issues:**
- Run authentication: Ensure token has proper repository permissions
- Test manually: `curl -H "Authorization: token YOUR_TOKEN" https://api.github.com/user`

**Atlassian MCP Issues:**
- Re-authenticate: Start `claude`, type `/mcp`, select `atlassian`, complete browser flow
- Check permissions: Ensure access to Nice CE CXOne Prod instance

**dx-claude MCP Issues:**
- SSH tunnel: `ssh <user-name>@34.212.153.83 -L 10002:do-de-mcp-server:80`
- Network: Check VPN connectivity

## Results

**✅ Full Success:** All mechanical checks pass + all MCP integrations working
**⚠️ Partial Success:** Mechanical setup complete but some MCP integrations failing
**❌ Setup Required:** Mechanical verification script shows failures to address first

After successful verification, your dx-claude environment is ready for development work with full MCP integration capabilities.
