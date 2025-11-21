# Send Message to Teams

## Purpose
Send notifications to Microsoft Teams channels with support for @mentions and markdown formatting. This is useful for notifying developers directly in Teams instead of via GitHub comments.

## When to Use
- Notify developers about important events (build failures, PR reviews needed, etc.)
- Send automated notifications from CI/CD pipelines
- Alert team members about critical issues
- Share status updates with the team

## Script Location
- **Script**: `skills/send-message-to-teams/send-teams-message.sh`
- **Symlink**: `scripts/send-teams-message.sh` (for convenience)

## Prerequisites
- Microsoft Teams Incoming Webhook URL
- `curl` command (pre-installed in most environments)
- `jq` command for JSON processing

## Configuration

### Webhook URL
The webhook URL can be provided in two ways:
1. **Environment variable** (recommended):
   ```bash
   export TEAMS_WEBHOOK_URL="https://your-webhook-url"
   ```
2. **Command line argument**:
   ```bash
   send-teams-message.sh -w "https://your-webhook-url" -m "Message"
   ```

### Default Webhook
The script uses this default webhook for DX team notifications:
```
https://niceonline.webhook.office.com/webhookb2/cf968e4b-bb70-4c43-aee0-a2f77456b074@7123dabd-0e87-4da9-9cb9-b7ec82011aad/IncomingWebhook/efc4f16c3a4647eb8e6b03c5d575896c/9040ee51-c29b-49d5-910d-5f06d6f59c92/V2ZeW5ls94Qjnx6Wj5D23Dp6a75oGe8qKnNd6NgG9mkXU1
```

## Usage

### Basic Usage
```bash
# Simple message
./send-teams-message.sh -m "Build completed successfully"

# Message with title
./send-teams-message.sh -t "Build Status" -m "Build completed successfully"
```

### Mentioning Users
To mention users in Teams, provide their email addresses:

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

# Code
./send-teams-message.sh -m "Run \`npm install\` to fix the issue"
```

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
| `-w, --webhook` | Override webhook URL | No | `$TEAMS_WEBHOOK_URL` |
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
    TEAMS_WEBHOOK_URL: ${{ secrets.TEAMS_WEBHOOK_URL }}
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
    TEAMS_WEBHOOK_URL: ${{ secrets.TEAMS_WEBHOOK_URL }}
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
Error: Webhook URL is required (use -w or set TEAMS_WEBHOOK_URL environment variable)
```
**Solution**: Set the `TEAMS_WEBHOOK_URL` environment variable or use the `-w` flag.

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

## Notes

- The script uses Teams Adaptive Cards v1.4 format
- Mentions are extracted from email addresses and formatted automatically
- Colors should be in hex format without the `#` symbol
- The script returns exit code 0 on success, 1 on failure
- Temporary response files are stored in `/tmp/teams-response.txt`

## Related Documentation

- [Microsoft Teams Incoming Webhooks](https://docs.microsoft.com/en-us/microsoftteams/platform/webhooks-and-connectors/how-to/add-incoming-webhook)
- [Adaptive Cards Designer](https://adaptivecards.io/designer/)
- [Adaptive Cards Schema](https://adaptivecards.io/explorer/)

## See Also

- GitHub Actions workflow: `.github/workflows/phpstan-baseline-medals.yml` (platform-backend)
- Teams webhook action: https://github.com/Skitionek/notify-microsoft-teams
