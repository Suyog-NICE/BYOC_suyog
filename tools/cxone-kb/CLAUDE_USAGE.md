# cxone-kb CLI Tool - Usage Guide for Claude

This CLI tool allows you to interact with the dx-knowledge-base API instead of using Chroma MCP directly.

## Why Use This Tool?

1. **Automatic validation**: Fields are validated against the API before submission, preventing errors
2. **Better error messages**: Validation errors are displayed with field-specific details and valid options
3. **Dynamic field choices**: Valid values are fetched from the API, staying in sync with backend changes
4. **Consistent authentication**: Uses GitHub tokens with proper JWT signing
5. **Semantic search**: Full support for AI-powered semantic search
6. **Rich filtering**: Filter by collection, team, workstream, category, domain, etc.
7. **Verification workflow**: Approve or reject knowledge entries
8. **JSON output**: Easy to parse for automated workflows

## Quick Start

The tool is located at `/home/jiri-bok/projects/dx-claude/tools/cxone-kb`

Run commands using:
```bash
cd /home/jiri-bok/projects/dx-claude/tools/cxone-kb
./dist/index.js <command>
```

## Required Environment Variables

Before using, ensure these environment variables are set:
- `GITHUB_TOKEN` - Your GitHub personal access token
- `JWT_SECRET` - JWT secret used by dx-knowledge-base (same as jenkins-dashboard)

Optional:
- `DX_KNOWLEDGE_BASE_URL` - API URL (defaults to QA environment)

## Common Use Cases for Claude

### 1. Search for Relevant Knowledge

When you need to find information before implementing something:

```bash
./dist/index.js list \
  --search "feature toggle removal" \
  --collection learnings \
  --only-verified \
  --limit 5
```

### 2. Store Learnings After Code Reviews

After receiving code review feedback, store the learning:

```bash
./dist/index.js put \
  --collection learnings \
  --description "Feature toggle removal requires updating test snapshots" \
  --content "When removing feature toggles, all test snapshot files need..." \
  --team dx \
  --category code-review \
  --source-type code-review \
  --repository "BrandEmbassy/platform-backend"
```

### 3. Document Work History

After completing a task, document what was done:

```bash
./dist/index.js put \
  --collection work_history \
  --description "Added AI Knowledge Base to jenkins-dashboard" \
  --content "Created complete Knowledge Base feature with semantic search..." \
  --team dx \
  --workstream automation \
  --source-url "https://github.com/BrandEmbassy/jenkins-dashboard/pull/226"
```

### 4. Store Temporary Information

For time-sensitive information like release plans:

```bash
./dist/index.js put \
  --collection temporary_information \
  --description "dx-knowledge-base QA deployment plan" \
  --content "Steps: 1. Deploy to QA... 2. Verify health check..." \
  --expires-at "2025-12-31T00:00:00Z" \
  --team dx
```

### 5. Get Field Options

Before creating an entry, check what values are valid:

```bash
# Human-readable format (default)
./dist/index.js fields

# Alternative commands (same output)
./dist/index.js list-filter-options
./dist/index.js options

# Get raw JSON for parsing
./dist/index.js fields --json
```

This returns all valid choices for:
- teams
- domains
- categories
- workstreams
- source types
- collections

The tool automatically validates these fields before submission, showing you exactly what values are valid if you make a mistake.

### 6. Verify an Entry

When you've confirmed information is accurate:

```bash
./dist/index.js verify <entry-id>
```

### 7. Reject an Entry

When information is incorrect or duplicate:

```bash
./dist/index.js reject <entry-id> --reason "Duplicate of existing entry"
```

## Handling Validation Errors

The tool validates fields **before** submitting to the API by fetching valid choices from `/api/v1/knowledge-fields`. When validation fails, you'll see clear error messages:

```
❌ Validation Errors:

  Invalid team: "wrong-team"
  Valid teams: dx, platform, channels, devops, qa

  Invalid collection: "bad-collection"
  Valid collections: learnings, work_history, temporary_information

Tip: Run cxone-kb list-filter-options to see all valid values.
Or use --no-validate to skip validation (not recommended).
```

This provides:
- **Immediate feedback** without making API calls
- **Exact valid values** shown in the error message
- **Helpful tips** to see all options with `list-filter-options`

Use these error messages to correct your command and retry. You can also run `./dist/index.js list-filter-options` first to see all valid options.

## Advanced Filtering

Combine multiple filters for precise results:

```bash
./dist/index.js list \
  --collection learnings \
  --team dx \
  --workstream automation \
  --category best-practices \
  --only-verified \
  --limit 10
```

## JSON Output Mode

For programmatic processing, use `--json`:

```bash
./dist/index.js list --search "PHP" --json | jq '.[] | {id, description}'
```

## Getting Help

Every command has detailed help:

```bash
./dist/index.js --help              # General help
./dist/index.js list --help         # List command help
./dist/index.js put --help          # Put command help
```

## Best Practices for Claude

1. **Search before creating**: Always search to avoid duplicates
2. **Use semantic search**: Don't just match keywords - describe what you're looking for
3. **Filter by verified**: Use `--only-verified` for production use
4. **Include metadata**: Always add team, category, etc. for better organization
5. **Check validation**: If `put` fails, read the error and adjust your payload
6. **Use JSON mode**: When processing results programmatically, use `--json`

## Example Workflow

**Task: Find and apply coding standards from previous work**

```bash
# 1. Search for relevant standards
./dist/index.js list \
  --search "coding standards PHP" \
  --collection learnings \
  --category best-practices \
  --only-verified \
  --limit 3

# 2. Get full details of a specific entry
./dist/index.js get <entry-id>

# 3. After applying the standards, document what was done
./dist/index.js put \
  --collection work_history \
  --description "Applied PHP coding standards to new feature" \
  --content "Used learnings from previous code reviews..." \
  --team dx
```

## Troubleshooting

**"GitHub token not found"**
- Set `GITHUB_TOKEN` environment variable

**"JWT_SECRET environment variable not found"**
- Set `JWT_SECRET` (same value as jenkins-dashboard uses)

**"No response from server"**
- Check `DX_KNOWLEDGE_BASE_URL` is correct
- Verify network connectivity
- Ensure the service is running

**Validation errors**
- Read the error messages carefully
- Use `./dist/index.js list-filter-options` to see valid options
- Check required fields: collection, description, content

## Debug Mode

Use `--debug` flag to see HTTP requests and responses:

```bash
./dist/index.js --debug list --search "feature toggle"
./dist/index.js --debug put --collection learnings --description "..." --content "..."
```

Debug mode output:
```
🔵 HTTP Request:
  Method: GET
  URL: https://dx-knowledge-base-eu1-qa.brandembassy.com/api/v1/knowledge
  Query Params: {
    "search": "feature toggle",
    "limit": 50,
    "offset": 0
  }
  Headers: {
    "Content-Type": "application/json",
    "Authorization": "Bearer eyJhbGciOiJ...[masked]"
  }

🟢 HTTP Response:
  Status: 200 OK
  URL: /knowledge
  Body: [
    {
      "id": "abc123",
      "collection": "learnings",
      ...
    }
  ]
```

This is useful for:
- **Troubleshooting API issues** - See exact requests and responses
- **Understanding data flow** - See what data is sent and received
- **Debugging authentication** - Verify JWT tokens are generated correctly (partially masked)
- **Debugging validation** - See if validation happens before or after API call

## Insecure Mode (Disable SSL Verification)

For development/testing environments with self-signed certificates or SSL issues:

```bash
# Disable SSL verification
./dist/index.js --insecure list

# Short form
./dist/index.js -k list

# Combine with debug mode
./dist/index.js --debug --insecure list --search "test"
```

**⚠️ Security Warning:** Only use `--insecure` in development/testing environments. This flag disables SSL certificate verification, making connections vulnerable to man-in-the-middle attacks. Never use in production.

**When to use:**
- Testing against local development servers with self-signed certificates
- Troubleshooting SSL/TLS issues
- Working with `*.brandembassy.test` domains
- Development environments without proper SSL certificates

When `--insecure` is combined with `--debug`, you'll see:
```
⚠️  SSL verification disabled (insecure mode)
```
