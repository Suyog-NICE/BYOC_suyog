---
name: "Send Message to Teams"
description: "Send notifications to Microsoft Teams channels with support for @mentions, markdown formatting, and code blocks with syntax highlighting"
when_to_use: "When sending Teams notifications from local environment or CI/CD pipelines - especially after storing learnings in ChromaDB, completing work, or alerting developers about important events"
allowed-tools: "Bash(node skills/send-message-to-teams/send-teams-message.js:*), Bash(node:*)"
---

# Send Message to Teams

## Purpose
Send notifications to Microsoft Teams channels with support for @mentions and markdown formatting. This is useful for notifying developers directly in Teams instead of via GitHub comments.

## When to Use
- Notify developers about important events (build failures, PR reviews needed, etc.)
- Send automated notifications from CI/CD pipelines
- Alert team members about critical issues
- Share status updates with the team

## Script Location
- **Script**: `skills/send-message-to-teams/send-teams-message.js` (Node.js)
- **Symlink**: `scripts/send-teams-message.sh` → `send-teams-message.js` (for convenience)

## Prerequisites
- Microsoft Teams Incoming Webhook URL
- Node.js (v14 or higher)

## Configuration

### Webhook URL
The webhook URL can be provided in three ways (in order of precedence):

1. **Command line argument**:
   ```bash
   send-teams-message.sh -w "https://your-webhook-url" -m "Message"
   ```

2. **Environment variable** (recommended for CI/CD):
   ```bash
   export DX_CLAUDE_TEAMS_WEBHOOK_URL="https://your-webhook-url"
   ```

3. **`.env` file** (recommended for local development):
   - Copy `.env.dist` to `.env` in the project root:
     ```bash
     cp .env.dist .env
     ```
   - Edit `.env` and add your webhook URL:
     ```bash
     DX_CLAUDE_TEAMS_WEBHOOK_URL=https://your-webhook-url
     ```
   - The `.env` file is excluded from git for security

## Usage

### Basic Usage
```bash
# Simple message
./send-teams-message.sh -m "Build completed successfully"

# Message with title
./send-teams-message.sh -t "Build Status" -m "Build completed successfully"
```

### Mentioning Users
To mention users in Teams, provide their email addresses using the `-u` parameter:

```bash
# Mention single user
./send-teams-message.sh \
  -m "Please review PR #123" \
  -u "john.doe@example.com"

# Mention multiple users
./send-teams-message.sh \
  -t "PR Review Needed" \
  -m "Please review PR #123" \
  -u "john.doe@example.com,jane.smith@example.com"
```

**Important**: Use the full email address with the `-u` parameter (e.g., `antonin.faltynek@nice.com`). Do NOT use `@username` format in the message body - the script will automatically handle the mention formatting.

The script will:
- Automatically extract names from email addresses
- Add `<at>Name</at>` tags to the message
- Configure Teams to notify the mentioned users

### Markdown Formatting
The script supports markdown formatting:

```bash
# Bold and italic
./send-teams-message.sh -m "**Important**: This is *urgent*"

# Links
./send-teams-message.sh -m "Check [this PR](https://github.com/org/repo/pull/123)"

# Lists
./send-teams-message.sh -m "Tasks:\n- Review code\n- Run tests\n- Deploy"

# Inline code
./send-teams-message.sh -m "Run \`npm install\` to fix the issue"
```

### Code Blocks

The script automatically converts markdown code blocks (` ``` `) into Teams Adaptive Card CodeBlock elements with proper formatting:

```bash
./send-teams-message.sh -m "Example code:

\`\`\`php
\$users = User::where('active', true)->get();
foreach (\$users as \$user) {
    echo \$user->name;
}
\`\`\`

This preserves indentation and formatting."
```

**Features:**
- ✅ Preserves line breaks and indentation
- ✅ Line numbers automatically added by Teams
- ✅ Monospace font for readability
- ✅ Syntax highlighting for supported languages

**Syntax Highlighting:**
The JavaScript version correctly includes language specifications in CodeBlock elements, enabling syntax highlighting in Teams. Specify the language after the opening code fence:

```bash
./send-teams-message.sh -t "Code Example" -m "Description here:

\`\`\`php
\$users = User::all();
foreach (\$users as \$user) {
    echo \$user->name;
}
\`\`\`

More text after the code block."
```

**Supported Languages:**
Specify the language identifier after the opening ` ``` ` to enable syntax highlighting:
- `bash`, `shell`, `sh`
- `c`, `cpp`, `csharp`, `cs`
- `css`
- `go`
- `html`
- `java`
- `javascript`, `js`
- `json`
- `php`
- `python`, `py`
- `ruby`, `rb`
- `rust`
- `sql`
- `typescript`, `ts`
- `xml`
- `yaml`, `yml`

**Limitations:**
1. **Single backticks** (`` `inline code` ``) are not converted - only triple backtick code blocks (` ``` `)
2. **Message size limit**: Teams Adaptive Cards have a ~28KB payload limit - very large messages may fail
3. **Empty code blocks**: Automatically skipped to avoid rendering issues
4. **Client support**: CodeBlock elements work best in Teams web and desktop clients
5. **Unsupported languages**: If a language isn't in the supported list, code will display without syntax highlighting

### Custom Theme Color
```bash
# Success (green)
./send-teams-message.sh -m "Deploy successful" -c "28a745"

# Warning (yellow)
./send-teams-message.sh -m "Warning: High memory usage" -c "ffc107"

# Error (red)
./send-teams-message.sh -m "Build failed" -c "dc3545"

# Default (blue)
./send-teams-message.sh -m "Information" -c "0078D7"
```

## Command-Line Options

| Option | Description | Required | Default |
|--------|-------------|----------|---------|
| `-m, --message` | Message text | Yes | - |
| `-t, --title` | Message title/subject | No | - |
| `-u, --mentions` | Comma-separated email addresses to mention | No | - |
| `-c, --color` | Theme color in hex format | No | 0078D7 |
| `-w, --webhook` | Override webhook URL | No | `$DX_CLAUDE_TEAMS_WEBHOOK_URL` or `.env` file |
| `-h, --help` | Show help message | No | - |

## Examples

### Example 1: CI/CD Build Notification
```bash
#!/bin/bash
if [[ $BUILD_STATUS == "success" ]]; then
    ./send-teams-message.sh \
        -t "✅ Build Successful" \
        -m "Build #$BUILD_NUMBER completed successfully" \
        -c "28a745"
else
    ./send-teams-message.sh \
        -t "❌ Build Failed" \
        -m "Build #$BUILD_NUMBER failed. Check [logs](https://ci.example.com/logs/$BUILD_NUMBER)" \
        -u "devops@example.com" \
        -c "dc3545"
fi
```

### Example 2: PR Review Request
```bash
#!/bin/bash
./send-teams-message.sh \
    -t "📝 PR Review Needed" \
    -m "**PR #${PR_NUMBER}**: ${PR_TITLE}

Please review this PR:
- Adds new feature for user authentication
- Includes unit tests
- Updates documentation

[View PR](${PR_URL})" \
    -u "${REVIEWERS}" \
    -c "0078D7"
```

### Example 3: Error Alert
```bash
#!/bin/bash
./send-teams-message.sh \
    -t "🚨 Critical Error Detected" \
    -m "**Service**: ${SERVICE_NAME}
**Error**: ${ERROR_MESSAGE}
**Time**: $(date)
**Action Required**: Immediate investigation needed

[View Logs](${LOGS_URL})" \
    -u "oncall@example.com,manager@example.com" \
    -c "dc3545"
```

## Integration with GitHub Actions

### Using in Workflow
```yaml
- name: Notify Teams
  env:
    DX_CLAUDE_TEAMS_WEBHOOK_URL: ${{ secrets.DX_CLAUDE_TEAMS_WEBHOOK_URL }}
  run: |
    ./scripts/send-teams-message.sh \
      -t "Deploy Status" \
      -m "Deployment to production completed" \
      -u "team@example.com"
```

### With Conditional Notifications
```yaml
- name: Notify on Failure
  if: failure()
  env:
    DX_CLAUDE_TEAMS_WEBHOOK_URL: ${{ secrets.DX_CLAUDE_TEAMS_WEBHOOK_URL }}
  run: |
    ./scripts/send-teams-message.sh \
      -t "❌ Workflow Failed" \
      -m "Workflow '${{ github.workflow }}' failed in run #${{ github.run_number }}" \
      -u "${{ secrets.ONCALL_EMAIL }}" \
      -c "dc3545"
```

## Output

### Success
```
Sending message to Teams...
✅ Message sent successfully to Teams
```

### Failure
```
Sending message to Teams...
❌ Failed to send message to Teams
HTTP Status Code: 400
Response: {"error": "Invalid request"}
```

## Troubleshooting

### Common Issues

**1. Webhook URL not found**
```
Error: Webhook URL is required (use -w, set DX_CLAUDE_TEAMS_WEBHOOK_URL environment variable, or add it to .env file)
```
**Solution**:
- For local development: Copy `.env.dist` to `.env` and add your webhook URL
- For CI/CD: Set the `DX_CLAUDE_TEAMS_WEBHOOK_URL` environment variable
- Alternatively: Use the `-w` flag to provide the URL directly

**2. JSON parsing errors**
Ensure `jq` is installed:
```bash
# Ubuntu/Debian
sudo apt-get install jq

# macOS
brew install jq
```

**3. Mentions not working**
- Ensure email addresses are valid
- Users must be in the same tenant as the Teams channel
- Check that the webhook has permission to mention users

**4. Markdown not rendering**
- Some markdown features may not be supported by Teams Adaptive Cards
- Complex markdown may need to be simplified
- Test with basic markdown first

**5. Syntax highlighting not working in code blocks**
- Verify the language is in the supported languages list
- Check that the language identifier is lowercase (e.g., `php`, `javascript`, not `PHP`, `JavaScript`)
- Ensure Node.js is installed and available
- Use the script via the symlink or directly: `node skills/send-message-to-teams/send-teams-message.js`

## Notes

- The script is written in **Node.js** for better string handling and JSON generation
- Uses Teams Adaptive Cards v1.4 format
- Mentions are extracted from email addresses and formatted automatically
- Colors should be in hex format without the `#` symbol
- The script returns exit code 0 on success, 1 on failure
- Markdown code blocks (` ``` `) are automatically converted to CodeBlock elements with proper language specification
- **Syntax highlighting works** when languages are correctly specified (lowercase language identifiers)

## Related Documentation

- [Microsoft Teams Incoming Webhooks](https://docs.microsoft.com/en-us/microsoftteams/platform/webhooks-and-connectors/how-to/add-incoming-webhook)
- [Adaptive Cards Designer](https://adaptivecards.io/designer/)
- [Adaptive Cards Schema](https://adaptivecards.io/explorer/)

## See Also

- GitHub Actions workflow: `.github/workflows/phpstan-baseline-medals.yml` (platform-backend)
- Teams webhook action: https://github.com/Skitionek/notify-microsoft-teams
