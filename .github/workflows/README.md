# DX Claude Assistant Workflow

A reusable GitHub Actions workflow that provides AI assistance through Claude in repository events.

## Features

- **Configurable trigger phrase** (default: `@claude`)
- **Flexible prompt system** with fallback hierarchy
- **Adjustable conversation limits** to manage token usage
- **Multiple Claude models** supported via AWS Bedrock
- **Reusable workflow design** for cross-repository deployment

## Usage

### As a Reusable Workflow (Recommended)

Now available in the github-actions repository! Use it like this:

```yaml
# .github/workflows/claude-assistant.yml
name: Claude Assistant

on:
  issue_comment:
    types: [created]
  pull_request_review_comment:
    types: [created]
  issues:
    types: [opened, assigned]

jobs:
  claude-help:
    uses: BrandEmbassy/github-actions/.github/workflows/dx-claude-assistant.yml@master
    with:
      trigger_phrase: '@claude'          # Optional: custom trigger phrase
      prompt_file: 'CLAUDE_CI.md'        # Optional: custom prompt file path
      max_turns: 20                      # Optional: conversation turn limit
      model: 'eu.anthropic.claude-sonnet-4-20250514-v1:0'  # Optional: Claude model
      dx_claude_aws_region: 'eu-west-1'  # Optional: AWS region
      skip_checkout: false               # Optional: skip checkout step
    secrets:
      dx_claude_app_id: ${{ secrets.DX_CLAUDE_APP_ID }}
      dx_claude_app_private_key: ${{ secrets.DX_CLAUDE_APP_PRIVATE_KEY }}
      dx_claude_aws_role_to_assume: ${{ secrets.DX_CLAUDE_AWS_ROLE_TO_ASSUME }}
```

**Key Benefits:**
- **No trigger logic duplication** - The reusable workflow handles all event filtering internally
- **Configurable trigger phrases** - Set your own trigger phrase, defaults to `@claude`
- **Flexible checkout** - Skip checkout if your workflow handles it differently
- **Zero boilerplate** - Just call the workflow, no complex conditions needed

### Direct Usage (Current)

For testing in this repository:

```yaml
# This workflow responds to @claude mentions in:
# - Issue comments
# - PR review comments
# - New issues (in body text)
```

## Prompt File Hierarchy

The workflow uses this priority order for prompt files:

1. **Custom specified file** (via `prompt_file` input)
2. **CLAUDE_CI.md** - CI-specific instructions
3. **CLAUDE.md** - Default repository instructions
4. **Fallback** - Basic AI assistant prompt

## Configuration Options

| Input | Description | Default | Required |
|-------|-------------|---------|----------|
| `trigger_phrase` | Phrase to trigger Claude | `@claude` | No |
| `prompt_file` | Custom prompt file path | `''` (auto-detect) | No |
| `max_turns` | Maximum conversation turns | `20` | No |
| `model` | Claude model identifier | `eu.anthropic.claude-sonnet-4-20250514-v1:0` | No |
| `dx_claude_aws_region` | AWS Bedrock region | `eu-west-1` | No |
| `skip_checkout` | Skip the checkout step | `false` | No |
| `allowed_tools` | Comma-separated list of allowed MCP tools | Sensible GitHub MCP defaults | No |

### Required Secrets

| Secret | Description |
|--------|-------------|
| `dx_claude_app_id` | GitHub App ID for API access |
| `dx_claude_app_private_key` | GitHub App private key |
| `dx_claude_aws_role_to_assume` | AWS IAM role ARN for Bedrock access |

**Note**: The workflow supports backward compatibility - if the new `dx_claude_*` secrets are not found, it will fall back to the original `DX_CLAUDE_*` naming convention.

## Example CLAUDE_CI.md

Create a `CLAUDE_CI.md` file in your repository root for system-level instructions:

```markdown
# Claude CI Agent Instructions

You are Claude running in a **GitHub Actions environment** with significant constraints.

## Environment Constraints

### Hard Limitations
- **No MCP server access** - No JIRA, Chroma memory, database queries, or external services
- **Limited conversation turns** - Be efficient and decisive (default: 20, configurable via workflow)
- **Limited to repository contents** and basic bash/git commands

## Your Role
Provide quick, actionable assistance for:
- Code analysis and suggestions
- PR reviews and feedback
- Bug investigation using available tools
- Documentation updates

## Response Strategy & Turn Management

### Early Complexity Detection (Critical)
- **Turn 1-2**: Assess the request complexity immediately
- **Turn 3**: If you see the task requires almost all your turns, **stop and explain the limitation**
- **Don't burn through all turns** - leave a small buffer to avoid running out mid-task
```

The workflow automatically provides context like repository name, event type, and user request separately.

## Testing

Test the workflow by:

1. Creating an issue with `@claude help me with this bug`
2. Commenting on a PR with `@claude review this change`
3. Adding a review comment with `@claude what's wrong here?`

## Migration from v0.x

If migrating from the older claude-code-action format:

- Replace `claude_args` embedded prompts with separate `prompt` input
- Use `workflow_call` triggers instead of duplicating workflow code
- Update secret names to match the configurable format

## Advanced Usage

### Custom Models

```yaml
with:
  model: 'eu.anthropic.claude-4-0-sonnet-20250805-v1:0'  # Latest model
```

### Environment-Specific Configuration

```yaml
with:
  prompt_file: 'prompts/production-claude.md'  # Custom prompt location
  dx_claude_aws_region: 'us-east-1'            # Different region
```

### Custom Checkout Handling

```yaml
jobs:
  custom-claude:
    uses: BrandEmbassy/github-actions/.github/workflows/dx-claude-assistant.yml@master
    with:
      skip_checkout: true  # Handle checkout in calling workflow
      trigger_phrase: '@ai-help'  # Custom trigger phrase
    # ... secrets
```

### Tool Permission Control

```yaml
with:
  allowed_tools: 'mcp__github__create_issue_comment,mcp__github__get_issue'  # Minimal permissions
```

### Conservative Token Usage

```yaml
with:
  max_turns: 10  # Reduced for cost control
```
